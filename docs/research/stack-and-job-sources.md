# job-watcher: stack and job-source research

*Researched 2026-11-08 against primary sources (official docs, API references, ToS pages). Each claim has an inline citation [n]. Anything I could not confirm from a primary source is labelled **UNVERIFIED**.*

---

## TL;DR

**Recommended stack:** a **Swift/SwiftUI menu-bar app**. It uses `MenuBarExtra` for the UI, `UserNotifications` for alerts, `SMAppService.mainApp` for launch at login, `NSBackgroundActivityScheduler` for energy-aware polling, and SwiftData or SQLite for the list of postings already seen.
- **Runner-up:** a launchd agent that runs a small Node or Python script, with `terminal-notifier` for alerts. It's the quickest to build and easy to test, but it has no UI.
- Electron and Tauri both work. Neither brings anything this single-Mac, single-user app needs, and Electron's login-item support says it needs code signing and notarization to work reliably [9].

**Recommended starter sources (11):**
- **Remote-board feeds:**
  - We Work Remotely programming RSS [29]
  - Remote OK JSON or RSS with `?tag=` [27]
  - Remotive API [30]
  - Himalayas search API (supports a `country` filter) [31]
  - Jobicy API (`industry=engineering`) [32]
- **Hacker News:** "Ask HN: Who is hiring?" via the official HN Firebase API [33].
- **ATS boards** for companies the owner picks:
  - Greenhouse [19]
  - Lever [20]
  - Ashby [21]
- **Optional:** Workable's public account endpoint [22].
- **Regional (Ghana):** no automated option. Jobberman's ToS bans scraping [40], so use its built-in email alerts [39].

**Top 3 open decisions for the owner:**
1. **Which companies to track** on Greenhouse, Lever and Ashby. These adapters need a board token or company slug for each company. They can't search across companies.
2. **Remote eligibility policy.** Does the owner want only "worldwide" or Africa/Ghana-eligible remote roles, or every remote role? Himalayas, Jobicy and Remotive expose location restrictions [30][31][32]. Most other sources only give free text.
3. **The keyword list and poll cadence.** Some sources ask for slow polling: Remotive at most 4 fetches a day with a 24-hour delay [30], Jobicy at most once an hour [32], and Himalayas data refreshes daily [31]. The owner needs to accept that "new" means hours late for these sources, not minutes.

---

## Part 1: Stack for the Mac app

### 1.1 Swift / SwiftUI (recommended)

| Concern | What the primary sources say |
|---|---|
| Toolchain | Current Xcode 27.1 and 27.2 (and the 27.3 beta) require **macOS Tahoe 26.6 or later** [1]. If the owner's Mac runs an older macOS, an older Xcode is needed. |
| Menu-bar UI | `MenuBarExtra` (macOS 13+) is a scene that "renders itself as a persistent control in the system menu bar". A menu-bar-only app sets `LSUIElement = true` to hide its Dock icon. A `.window` style gives a popover-like panel [2]. |
| Notifications | `UNUserNotificationCenter.requestAuthorization(options:)`. The first call prompts the user, and later calls don't. A `.provisional` option delivers quiet notifications without a prompt [5]. |
| Launch at login | `SMAppService.mainApp.register()` (macOS 13+). It registers the app "so it can begin launching subject to user approval". `status` reports the state, and `openSystemSettingsLoginItems()` opens the approval pane [3]. |
| Scheduling | `NSBackgroundActivityScheduler` lets "the system flexibility to determine the most efficient time to execute based on energy usage, thermal conditions, and CPU use". Apple lists "periodic content fetches" and "activities occurring in intervals of 10 minutes or more" as intended uses. You set `interval`, `tolerance` and `repeats`, and can check `shouldDefer` (for example, after the Mac moves to battery) [4]. A plain `Timer` also works but gets none of these energy heuristics [4]. |
| Persistence | SwiftData (macOS 14+) is described as usable for "a lightweight caching mechanism" over remote web data and supports `#Unique` constraints [7]. A single SQLite table works too. SwiftData is optional. |
| Testing | Swift Testing is Apple's framework "for creating and running tests in both Swift packages and Xcode projects" [8]. Put the source adapters and diff logic in a Swift package so they can be unit-tested against recorded JSON and RSS fixtures. |
| Signing (personal use) | On Apple silicon, "any executable must be signed before it's allowed to run… a simple ad-hoc signature is sufficient". Xcode and `ld` apply ad-hoc signatures automatically at link time. Ad-hoc-signed binaries "cannot pass through Gatekeeper". That doesn't matter for an app built locally and run on the same Mac [6]. |
| Unsigned notifications | **UNVERIFIED.** The Apple pages I read [3][5] don't say whether `UNUserNotificationCenter` or `SMAppService` needs a Developer ID or team signature, rather than an ad-hoc one. A free Apple ID "Personal Team" signature is the low-risk choice if ad-hoc causes trouble. Test this first, as the very first spike. |
| Idle memory | Apple doesn't document it (**UNVERIFIED**). With no bundled runtime, a native app is expected to be the lightest of the four options. |

### 1.2 Electron

- **Tray:** `Tray` runs in the main process. On macOS it uses template images, at 16×16 plus 32×32@2x, so the icon adapts to light and dark menu bars. `setTitle()` shows text next to the icon [10].
- **Notifications:** the main-process `Notification` module. The docs describe macOS notifications as "straightforward" and say longer text is truncated at 256 bytes [11]. The docs I read don't say whether signing is needed for notifications (**UNVERIFIED**).
- **Launch at login:**
  - `app.setLoginItemSettings({ openAtLogin, type: 'mainAppService' })` is backed by `SMAppService` service types [9].
  - **Gotcha:** the docs say the app "should be code signed and notarized for login item settings to work reliably". Without that, `openAtLogin` "may silently fail" [9]. That counts against a personal, unsigned build.
  - `openAsHidden` was removed in Electron 45 [9].
- **Toolchain:** Node and npm. Packaging uses electron-builder or Forge.
- **Footprint:** idle memory isn't officially documented. The figures in third-party articles (about 168 MB for Electron versus about 42 MB for Tauri) come from unofficial benchmarks (**UNVERIFIED**).
- **Testing:** standard JavaScript and TypeScript tooling, such as Vitest or Jest, for the adapters.

### 1.3 Tauri v2

- **Size:** "A minimal Tauri app can be less than 600KB in size", because it uses "the web view already available on every user's system" [12]. Tauri doesn't publish official memory figures [12].
- **Toolchain:**
  - Rust via rustup, plus the Xcode Command Line Tools (full Xcode only for iOS) [13].
  - Node only if you use a JavaScript frontend [13].
  - The notification and autostart plugins need **Rust ≥ 1.90** [14][15].
- **Tray:** enable the `tray-icon` Cargo feature and use `TrayIconBuilder` in `setup`. The tray docs have no macOS-specific notes [16].
- **Notifications:** `tauri-plugin-notification`. The flow is `isPermissionGranted()`, then `requestPermission()`, then `sendNotification()` [14]. The docs don't cover macOS signing, or how notifications behave when the app is unbundled in dev mode (**UNVERIFIED**).
- **Autostart:** `tauri-plugin-autostart` with `MacosLauncher::LaunchAgent`. It provides `enable()`, `isEnabled()` and `disable()`, and the commands must be allowed in the capabilities file [15].
- **Testing:** `cargo test` for Rust adapters, or JavaScript tests if the logic lives in the frontend.

### 1.4 Non-GUI: launchd agent + script

- **Per-user agents:** a plist in `~/Library/LaunchAgents`, owned by the user and not group- or world-writable. These agents run only while the user is logged in [17].
- **Schedule:** `StartInterval`, for example `300` for every 5 minutes, or the cron-like `StartCalendarInterval` [17]. The archive page doesn't cover sleep behaviour (**UNVERIFIED**: timers are generally reported not to fire during sleep).
- **Notifications:** `terminal-notifier` (macOS 10.10+, `brew install terminal-notifier`).
  - `-title`, `-message` and `-open URL` cover the basics, and clicking can open the posting [18].
  - It ships as an app bundle because "NSUserNotification doesn't work from a Foundation tool" [18].
  - The alert style is set per app in System Settings → Notifications [18].
- **Pros:** the fastest to build. The logic is a plain CLI that's trivial to unit-test, and SQLite or a JSON file is enough for state.
- **Cons:** no UI for managing sources. Login and launch are managed by hand with `launchctl`. `terminal-notifier` depends on the deprecated `NSUserNotification` API, so there's long-term risk (that's an inference from [18]).

### 1.5 Recommendation

1. **Swift/SwiftUI.** Every requirement maps to a first-party API: menu bar [2], notifications [5], login item [3], and energy-aware periodic fetch [4]. There's no bundled runtime, and ad-hoc signing for local use is automatic [6]. The source adapters can live in a testable Swift package [8].
2. **Runner-up: launchd + script.** Choose it if the owner wants results this week and doesn't mind a config file instead of a UI. The fetch, diff and notify core can later move into the Swift app, or be called by it.
- **Electron:** excluded mainly because of the signing and notarization caveat on login items [9] and its heavier runtime.
- **Tauri:** a reasonable third choice if the owner prefers web UI and Rust. It adds a Rust toolchain and plugin permissions without a clear benefit for one Mac.

---

## Part 2: Job sources

### 2.1 ATS company boards (per-company; the owner supplies the slug or token)

- **Greenhouse Job Board API (A)** [19]
  - **Endpoint:** `GET https://boards-api.greenhouse.io/v1/boards/{board_token}/jobs`. **No auth for GET**, because job board data is public. Only the application POST needs Basic Auth.
  - **List fields:** `id`, `internal_job_id`, `title`, `updated_at`, `requisition_id`, `location`, `absolute_url`, `language`, `metadata`.
  - **`?content=true`** adds the description, `departments` and `offices`. `first_published` appears only in the single-job response.
  - **Departments:** `/departments` returns the departments with their jobs, so filtering by an Engineering department is possible client-side.
  - **Not documented:** rate limits, and any server-side keyword filter.
- **Lever Postings API (A)** [20]
  - **Endpoint:** `GET https://api.lever.co/v0/postings/{site}?mode=json`. An API key is documented only for the apply POST.
  - **Server-side filters:** `team`, `location`, `commitment`, `department` and `level`. Values are case-sensitive, and multiple values are OR'ed. Pagination uses `skip` and `limit`.
  - **Fields:** `id`, `text` (the title), `categories{location, commitment, team, department, allLocations}`, `hostedUrl`, `applyUrl`, `workplaceType`, and optional `salaryRange`.
  - **Not documented in the README:** `createdAt` (**UNVERIFIED**), so use unseen `id` to detect new postings.
  - **Rate limit:** 2 requests per second is documented for application POSTs only.
  - **Source note:** I read the README through a mirror, because github.com wasn't reachable from this session.
- **Ashby Public Job Posting API (A)** [21]
  - **Endpoint:** `GET https://api.ashbyhq.com/posting-api/job-board/{JOB_BOARD_NAME}?includeCompensation=true`. The example uses no credentials.
  - **Fields:** `title`, `location`, `department`, `team`, `isRemote`, `workplaceType` (OnSite/Remote/Hybrid), `employmentType`, `publishedAt`, `jobUrl`, `applyUrl`, `isListed`, and `secondaryLocations`.
  - **No `id` field is documented**, so use `jobUrl` as the stable key.
  - **Not documented:** rate limits.
- **Workable (A/B)** [22]
  - **Endpoint:** Workable's help centre documents `https://www.workable.com/api/accounts/{subdomain}?details=true` as a public endpoint with no token. It has sibling `/locations` and `/departments` endpoints.
  - **Not documented:** fields, rate limits and terms, so treat the response shape as semi-documented.
- **SmartRecruiters (B, unclear)**
  - **Endpoint:** `GET https://api.smartrecruiters.com/v1/companies/{companyIdentifier}/postings` with `q`, `limit`, `offset`, `country` and `department` [24].
  - **Conflicting auth docs:** the endpoints page shows unauthenticated examples [24], but the Posting API page says credentials are required, and its warning is about *internal* postings [23]. **UNVERIFIED** whether public postings need a key.
- **Recruitee (B/C)**
  - **Auth:** the support article says "The Careers Site API requires authentication", using a token created by the *company* [25]. The reference page lists `/offers` without a base URL or auth detail [26].
  - **Verdict:** not usable for a third party without the employer's token, as documented. **UNVERIFIED** whether the old unauthenticated `{company}.recruitee.com/api/offers` still works.
- **Workday (B/C)**
  - **UNVERIFIED.** I found no primary documentation of a public job-posting API. The JSON behind career sites is undocumented and would be fragile.

### 2.2 Remote job boards

- **We Work Remotely (A)** [29]
  - **Feeds:** official RSS per category:
    - `…/categories/remote-full-stack-programming-jobs.rss`
    - `…/remote-back-end-programming-jobs.rss`
    - `…/remote-front-end-programming-jobs.rss`
    - `…/remote-devops-sysadmin-jobs.rss`
    - `…/remote-programming-jobs.rss`
  - **Terms:** anyone may use the feeds, "all we ask is that you attribute the links back".
- **Remote OK (A)** [27][28]
  - **Feeds:** `https://remoteok.com/api` (JSON) and `/remote-jobs.rss`. No auth. Filter with `?tag=dev` or `?tags=dev,python`.
  - **Terms:** credit Remote OK and link each listing to the original post [27]. The ToS require a hyperlink back wherever API data is used [28].
  - **Not documented:** rate limits, and the exact per-job field list (**UNVERIFIED**; I couldn't fetch the raw API).
- **Remotive (A, slow)** [30]
  - **Endpoint:** `GET https://remotive.com/api/remote-jobs` with `category` (slugs from `/api/remote-jobs/categories`), `search`, `company_name` and `limit`.
  - **Fields:** `id`, `url`, `title`, `company_name`, `category`, `job_type`, `publication_date`, `candidate_required_location`, `salary` and `description`.
  - **Limits:** **at most about 4 fetches a day**. More than 2 requests a minute is blocked. **Jobs are delayed 24 hours.**
  - **Terms:** attribution and a link back are required.
- **Himalayas (A)** [31]
  - **Endpoints:**
    - Browse: `GET /jobs/api` with `cursor` and `limit` (max 20).
    - Search: `GET /jobs/api/search` with `q`, `country`, `worldwide`, `seniority`, `employment_type`, `timezone` and `sort`.
    - Also an RSS feed of the latest 100 jobs.
  - **Fields:** `guid` (the dedup key), `title`, `locationRestrictions`, `timezoneRestrictions`, `pubDate`, `categories` and `applicationLink`.
  - **Limits:** with a free key, 60 requests a minute and 10,000 a day. HTTP 429 comes with `Retry-After`. The data refreshes daily.
  - **Terms:** a visible link to Himalayas, and use `applicationLink` unchanged.
- **Jobicy (A)** [32]
  - **Endpoint:** `GET https://jobicy.com/api/jobs` with `count`, `geo`, `industry` (for example `engineering`) and `tag`. The feed covers the **last 7 days**.
  - **Fields:** `id`, `url`, `jobTitle`, `companyName`, `jobIndustry`, `jobType`, `jobGeo`, `jobLevel` and `pubDate`.
  - **RSS:** `https://jobicy.com/jobs/feed`.
  - **Limits:** sync at most once an hour.
  - **Terms:** credit Jobicy with a link.
- **Working Nomads, Arc.dev, Wellfound (AngelList)**
  - **UNVERIFIED.** I found no primary API or feed documentation, and couldn't fetch their ToS. Search results were dominated by third-party scrapers, which suggests there's no official feed. Treat them as B/C until checked.
- **Welcome to the Jungle (Otta) (C)** [42]
  - The terms prohibit "automated tools (including robots, spiders, scrapers, or AI systems)" for accessing, copying or monitoring the site. The only exception is search-engine indexing.
  - The terms I read don't mention Otta. **UNVERIFIED** whether they cover the former Otta product.

### 2.3 Hacker News "Who is hiring?" (A)

- **API:** the official API lives at `https://hacker-news.firebaseio.com/v0/`. It needs no auth and the docs say "there is currently no rate limit" [33].
- **Endpoints:**
  - `/v0/user/{id}.json` returns `submitted`, a list of the user's stories and comments.
  - `/v0/item/{id}.json` returns `kids`, `text` (HTML), `time` and `by`.
  - `/v0/jobstories` returns up to 200 of the latest YC job stories [33].
- **Pattern:** fetch the newest monthly "Ask HN: Who is hiring?" story from the `whoishiring` account. That account name is an HN convention, not something the API docs state (**UNVERIFIED**). Then diff its top-level `kids`: each top-level comment is one posting, and its comment ID is a stable job ID.
- **No structured fields:** postings are free text, so title and location matching is heuristic. By convention, the first line looks like `Company | Role | Location | REMOTE`.
- **Algolia HN Search:** the docs page (hn.algolia.com/api) renders only with JavaScript and I couldn't read it. Its endpoints and rate limits are **UNVERIFIED**.

### 2.4 Aggregators

- **Adzuna (A, keyed)** [34][35][36]
  - **Endpoint:** `GET https://api.adzuna.com/v1/api/jobs/{country}/search/{page}?app_id=…&app_key=…` with `what`, `what_exclude`, `where`, `sort_by` and `results_per_page`.
  - **Fields:** `id`, `title`, `created`, `location{area, display_name}` and `category{label, tag}`.
  - **Terms:** the ToS allow personal job search and require an "Adzuna" attribution. Free keys are for evaluation, and the limits shown in your account apply.
  - **Ghana coverage:** **UNVERIFIED**. No country list was published on the pages I read, so Adzuna is useful only for remote roles indexed in other countries.
- **Jooble (A, very limited)** [37]
  - **Endpoint:** `POST https://jooble.org/api/{key}` with `keywords` and `location`.
  - **Limits:** each country domain needs its own key, and the free plan allows **500 requests per key, total for its lifetime**. That's unsuitable for polling.
- **Indeed (C)** [38]
  - The ToS ban bots and scripts in the Indeed Apply process, and I found no job-seeker API or RSS.
  - Its API terms cover employer and ATS integrations, with usage limits "in our sole discretion".
  - I didn't find the word "scraping" in the general terms I read. It may be in the "Site Rules" that the terms reference (**UNVERIFIED**).
- **LinkedIn Jobs (C)**
  - Its robots.txt blocked my fetch of LinkedIn's own "Prohibited software and extensions" page, and the User Agreement wasn't reachable (**UNVERIFIED** from primary). Secondary sources consistently report that the User Agreement prohibits scraping and bots.
  - LinkedIn has no public job-search API for individuals. Not recommended. Use LinkedIn's own job alerts.
- **Glassdoor (C)**
  - **UNVERIFIED** from primary; the ToS page wasn't reachable. Secondary summaries report a prohibition on scraping. Not recommended.
- **Google Jobs (C / not available)** [43]
  - Cloud Talent Solution is for organisations indexing *their own* jobs. It gives no access to Google Jobs results from other sites.

### 2.5 Ghana / Africa

- **Jobberman Ghana (C)**
  - The ToS ban "data mining, robots, screen scraping, or similar automated data gathering, extraction, or publication tools" [40].
  - The site offers **email and browser job alerts** for categories such as `/jobs/software-data` [39]. Use these instead.
- **BrighterMonday (C)**
  - It has the same anti-scraping clause [41]. Its sites cover Kenya, Uganda and Tanzania, and the terms don't mention Ghana [41].
- **GhanaJob, Jobsinghana**
  - **UNVERIFIED.** No primary pages surfaced, and I couldn't confirm feeds or ToS. Treat them as B/C and use their own alerts.
- **Andela (not a job board)** [44]
  - It's a vetted talent network: sign up, take assessments, then get matched. Its public jobs link points to Andela's *own* hiring on Ashby (`jobs.ashbyhq.com/andela`), which can be tracked with the Ashby adapter.
  - Turing-type platforms are presumably similar (**UNVERIFIED**).

### 2.6 Generic fallback: arbitrary URL, HTML diff

You can fetch a page, select a list with a CSS selector, and diff the item text and links. It's fragile for several reasons:
- Markup changes break the selector without any error.
- JavaScript-rendered pages (for example hn.algolia.com, which needs JavaScript) return empty HTML.
- Sites with relative dates ("Posted 6 days ago" on Jobberman [39]) have no stable timestamp.
- It often breaches ToS ([40][41][42]).

Offer it only as an "advanced, at your own risk" adapter, with a selector-health check that warns when zero items are matched.

### 2.7 Summary table

| Source | Class | Endpoint kind | Auth | Server-side filter | Stable ID | Posted date | Cadence / limits | Attribution |
|---|---|---|---|---|---|---|---|---|
| Greenhouse [19] | A | JSON per board | none (GET) | none (department via `/departments`) | `id` | `updated_at` (`first_published` on detail) | undocumented | – |
| Lever [20] | A | JSON per site | none (GET) | team/location/commitment/dept/level | `id` | not documented | undocumented | – |
| Ashby [21] | A | JSON per board | none shown | none | `jobUrl` (no id documented) | `publishedAt` | undocumented | – |
| Workable [22] | A/B | JSON per account | none | none documented | not documented | not documented | undocumented | – |
| SmartRecruiters [23][24] | B | JSON per company | unclear | `q`, country, dept | – | – | see docs | – |
| Recruitee [25] | C | JSON | employer token | – | – | – | – | – |
| We Work Remotely [29] | A | RSS per category | none | by category feed | RSS guid/link | RSS pubDate | not stated | link back |
| Remote OK [27][28] | A | JSON + RSS | none | `?tag(s)=` | (UNVERIFIED) | (UNVERIFIED) | not stated | link back |
| Remotive [30] | A | JSON | none | category, search | `id` | `publication_date` | ≤4 fetches/day, 24-hour delay | required |
| Himalayas [31] | A | JSON + RSS | optional key | q, country, worldwide, seniority… | `guid` | `pubDate` | 60/min, 10k/day; daily refresh | required |
| Jobicy [32] | A | JSON + RSS | none | industry, geo, tag | `id` | `pubDate` | ≤1 sync/hour | required |
| HN Who is hiring [33] | A | JSON (Firebase) | none | none (free text) | comment `id` | `time` | no rate limit stated | – |
| Adzuna [34–36] | A | JSON | app_id/key | what, what_exclude, where | `id` | `created` | account limits | required |
| Jooble [37] | A (limited) | JSON POST | key | keywords, location | `id` | `updated` | 500 lifetime requests | – |
| Indeed [38], LinkedIn, Glassdoor | C | – | – | – | – | – | – | – |
| WTTJ/Otta [42], Jobberman [40], BrighterMonday [41] | C | – | – | – | – | – | – | – |
| Google Jobs [43] | n/a | – | – | – | – | – | – | – |
| Working Nomads, Arc, Wellfound, GhanaJob, Jobsinghana, Workday | UNVERIFIED (assume B/C) | – | – | – | – | – | – | – |

### 2.8 Recommended starter set (11)

- **Remote-board feeds (5):**
  - WWR, with the 4 programming RSS feeds [29]
  - Remote OK `?tags=dev` [27]
  - Remotive, using the software-development category (check the slug via `/categories`) [30]
  - Himalayas search `q=engineer` with `country=Ghana` or `worldwide=true` [31]
  - Jobicy `industry=engineering` [32]
- **HN (1):** the current monthly Who is hiring thread [33].
- **ATS boards (3 kinds, about 5–20 companies):** Greenhouse, Lever and Ashby, for remote-friendly companies the owner chooses [19][20][21].
- **Optional (2):** Workable accounts [22], and Adzuna for a country where remote roles are indexed [34].
- **Regional:** Jobberman email alerts (no automation) [39][40].

### 2.9 Design implication

Sources group naturally into a small set of **typed adapters**, not "paste any URL":

| Adapter | Config | Notes |
|---|---|---|
| `GreenhouseBoard` | `board_token` | |
| `LeverSite` | `site`, optional `team`/`location` | |
| `AshbyBoard` | `board_name` | |
| `WorkableAccount` | `subdomain` | |
| `RSSFeed` | `url` | Covers WWR, the Remote OK RSS, Himalayas RSS and Jobicy RSS. |
| `JSONBoard` | – | One small mapper each for Remote OK, Remotive, Himalayas, Jobicy and Adzuna. |
| `HNWhoIsHiring` | – | |
| `HTMLSelector` | – | The fallback from 2.6, marked experimental. |

Design rules that follow from the docs:
- **Dedup key:** `(adapterKind, sourceScope, nativeID)`, with the canonical URL as the fallback. Ashby has no documented `id` [21].
- **Detecting new:** treat "unseen ID" as new, not "date > last check". Greenhouse's list has no publish date [19], Remotive is delayed 24 hours [30], and Himalayas refreshes daily [31].
- **Polling:** each adapter has a minimum poll interval that follows its docs, for example Remotive at 6 hours or more and Jobicy at 1 hour or more [30][32]. The scheduler runs at the fastest allowed interval.
- **Attribution:** every notification opens the original posting URL. That satisfies the attribution and link-back terms of WWR, Remote OK, Remotive, Himalayas and Jobicy [27][29][30][31][32].
- **First run:** seed the "seen" set silently, so the first fetch doesn't send hundreds of notifications.

---

## Part 3: Detecting "a software engineering / developer role"

**Structured category or tag fields that are usable server-side or client-side:**
- WWR: programming category feeds [29]
- Remotive: `category` [30]
- Jobicy: `industry=engineering` and `jobIndustry` [32]
- Himalayas: `categories` and `q` [31]
- Remote OK: `tags` [27]
- Lever: `team`/`department` filters [20]
- Greenhouse: `departments` with `content=true` [19]
- Ashby: `department`/`team` [21]
- Adzuna: `category` and `what_exclude` [35]

The department and team names are set by each company, so they vary. **Keyword matching is still needed** for HN (free text [33]) and as a second check everywhere else.

**Suggested default (judgement calls for the owner, not facts):**
- **Include (title, case-insensitive, word-boundary):** engineer, developer, programmer, SWE, software, frontend/front-end, backend/back-end, full-stack/fullstack, mobile, iOS, Android, web, DevOps, SRE, site reliability, platform engineer, infrastructure engineer, data engineer, ML engineer, QA automation, SDET, firmware, embedded.
- **Exclude (title):** sales engineer, solutions engineer, sales, account executive, recruiter, sourcer, talent, marketing, customer success, support engineer (debatable), designer, product manager, technical writer, intern (optional), "Head of Talent".
- **Ambiguous, so let the owner choose:**
  - Solutions, forward-deployed and developer-relations roles.
  - Engineering manager.
  - "Data scientist" and "analytics engineer".
  - Non-software engineering roles (mechanical, civil, electrical). These need an exclude list, or an include list anchored to "software".
- **Seniority and remote filters** are separate toggles: for example, exclude "staff/principal" or require "remote", plus a location policy using Himalayas `locationRestrictions` [31], Remotive `candidate_required_location` [30], Jobicy `jobGeo` [32] and Ashby `workplaceType` [21].

---

## Sources

1. Apple, Xcode system requirements: https://developer.apple.com/xcode/system-requirements
2. Apple, SwiftUI `MenuBarExtra`: https://developer.apple.com/documentation/swiftui/menubarextra
3. Apple, `SMAppService`: https://developer.apple.com/documentation/servicemanagement/smappservice
4. Apple, `NSBackgroundActivityScheduler`: https://developer.apple.com/documentation/foundation/nsbackgroundactivityscheduler
5. Apple, Asking permission to use notifications: https://developer.apple.com/documentation/usernotifications/asking-permission-to-use-notifications
6. Apple, macOS Big Sur 11.0.1 Universal Apps Release Notes (code signing): https://developer.apple.com/documentation/macos-release-notes/macos-big-sur-11_0_1-universal-apps-release-notes
7. Apple, SwiftData: https://developer.apple.com/documentation/swiftdata
8. Apple, Swift Testing: https://developer.apple.com/xcode/swift-testing
9. Electron, `app` API (`setLoginItemSettings`): https://electronjs.org/docs/latest/api/app
10. Electron, `Tray` API: https://electronjs.org/docs/latest/api/tray
11. Electron, Notifications tutorial: https://www.electronjs.org/docs/latest/tutorial/notifications (read via a mirror of the official docs repo)
12. Tauri, What is Tauri?: https://v2.tauri.app/start/
13. Tauri, Prerequisites: https://v2.tauri.app/start/prerequisites/
14. Tauri, Notification plugin: https://v2.tauri.app/plugin/notification/
15. Tauri, Autostart plugin: https://v2.tauri.app/plugin/autostart/
16. Tauri, System Tray: https://v2.tauri.app/learn/system-tray/
17. Apple (archive), Creating Launch Daemons and Agents: https://developer.apple.com/library/archive/documentation/MacOSX/Conceptual/BPSystemStartup/Chapters/CreatinglaunchdJobs.html
18. terminal-notifier README: https://github.com/julienXX/terminal-notifier (read via an npm-packaged copy of the README)
19. Greenhouse, Job Board API: https://developers.greenhouse.io/job-board.html
20. Lever, Postings API README: https://github.com/lever/postings-api (read via a mirror)
21. Ashby, Public Job Posting API: https://developers.ashbyhq.com/docs/public-job-posting-api
22. Workable Help Center, careers page / API article: https://help.workable.com/hc/en-us/articles/115012771647
23. SmartRecruiters, Posting API: https://developers.smartrecruiters.com/docs/posting-api
24. SmartRecruiters, Endpoints: https://developers.smartrecruiters.com/docs/endpoints
25. Recruitee Support, Careers Site API: https://support.recruitee.com/en/articles/1066282
26. Recruitee Docs, Intro to Careers Site API: https://docs.recruitee.com/reference/intro-to-careers-site-api
27. Remote OK Help, "Is there an API or RSS/JSON feed?": https://remoteok.featurebase.app/help/articles/3140840-is-there-an-api-or-rssjson-feed-of-remote-jobs
28. Remote OK, Terms: https://www.remoteok.com/legal
29. We Work Remotely, RSS feeds: https://weworkremotely.com/remote-job-rss-feed
30. Remotive, Remote Jobs API (official repo): https://github.com/remotive-com/remote-jobs-api
31. Himalayas, Remote Jobs API: https://himalayas.app/api
32. Jobicy, Remote Jobs API/RSS: https://jobicy.com/jobs-rss-feed
33. Hacker News API (official): https://github.com/HackerNews/API
34. Adzuna API overview: https://developer.adzuna.com/overview
35. Adzuna API search docs: https://developer.adzuna.com/docs/search
36. Adzuna API Terms of Service: https://developer.adzuna.com/docs/terms_of_service
37. Jooble REST API documentation: https://jooblehelpcenter.freshdesk.com/en/support/solutions/articles/60001448238-rest-api-documentation
38. Indeed, Terms of Service: https://www.indeed.com/legal
39. Jobberman Ghana, Software & Data jobs listing: https://jobberman.com.gh/jobs/software-data
40. Jobberman Ghana, Terms: https://www.jobberman.com.gh/terms
41. BrighterMonday, Terms & Conditions: https://www.brightermonday.co.ke/terms
42. Welcome to the Jungle, Terms of Use: https://solutions.welcometothejungle.com/en/terms-of-use
43. Google Cloud Talent Solution, Job Search basics: https://docs.cloud.google.com/talent-solution/job-search/docs/basics
44. Andela, Join: https://andela.com/join
