#!/usr/bin/env node
// Throwaway probe: checks candidate company job boards (Greenhouse, Lever, Ashby)
// and counts software roles open to the owner's region. Run on your Mac:
//   node scripts/probe-boards.mjs > docs/research/company-boards.txt
// Needs Node 18+ (built-in fetch). No dependencies.

const candidates = [
  // [company, ats, token]  — tokens are guesses; failures are reported, not fatal.
  ["GitLab", "greenhouse", "gitlab"],
  ["Canonical", "greenhouse", "canonical"],
  ["Remote.com", "greenhouse", "remotecom"],
  ["Grafana Labs", "greenhouse", "grafanalabs"],
  ["Elastic", "greenhouse", "elastic"],
  ["Mozilla", "greenhouse", "mozilla"],
  ["Wikimedia", "greenhouse", "wikimedia"],
  ["Sourcegraph", "greenhouse", "sourcegraph91"],
  ["Automattic", "greenhouse", "automatticcareers"],
  ["Andela", "greenhouse", "andela"],
  ["Flutterwave", "greenhouse", "flutterwave"],
  ["Chipper Cash", "greenhouse", "chippercash"],
  ["Moniepoint", "greenhouse", "moniepoint"],
  ["Toggl", "greenhouse", "toggl"],
  ["Vercel", "greenhouse", "vercel"],
  ["Paystack", "lever", "paystack"],
  ["Kuda", "lever", "kuda"],
  ["Yoco", "lever", "yoco"],
  ["mPharma", "lever", "mpharma"],
  ["Hubtel", "lever", "hubtel"],
  ["Kraken", "lever", "kraken123"],
  ["Ably", "lever", "ably"],
  ["Doist", "lever", "doist"],
  ["Deel", "ashby", "deel"],
  ["Supabase", "ashby", "supabase"],
  ["PostHog", "ashby", "posthog"],
  ["DuckDuckGo", "ashby", "duck-duck-go"],
  ["Zapier", "ashby", "zapier"],
  ["Oyster", "ashby", "oyster"],
  ["Zeepay", "ashby", "zeepay"],
];

const include = /\b(engineer|developer|software|programmer|front[- ]?end|back[- ]?end|full[- ]?stack|mobile|ios|android|web|devops|sre|platform|infrastructure)\b/i;
const exclude = /\b(sales engineer|solutions engineer|support engineer|recruit|talent|manager|director|vp|head of)\b/i;
const region = /\b(worldwide|anywhere|global|emea|africa|ghana|accra|utc|gmt)\b/i;

const urlFor = (ats, t) => ({
  greenhouse: `https://boards-api.greenhouse.io/v1/boards/${t}/jobs`,
  lever: `https://api.lever.co/v0/postings/${t}?mode=json`,
  ashby: `https://api.ashbyhq.com/posting-api/job-board/${t}`,
})[ats];

function normalise(ats, body) {
  if (ats === "greenhouse") return body.jobs.map(j => ({ title: j.title, loc: j.location?.name ?? "" }));
  if (ats === "lever") return body.map(j => ({ title: j.text, loc: [j.categories?.location, ...(j.categories?.allLocations ?? []), j.workplaceType].filter(Boolean).join(" / ") }));
  return body.jobs.map(j => ({ title: j.title, loc: [j.location, j.isRemote ? "remote" : "", ...(j.secondaryLocations ?? []).map(s => s.location)].filter(Boolean).join(" / ") }));
}

const ok = [], failed = [];
for (const [company, ats, token] of candidates) {
  const url = urlFor(ats, token);
  try {
    const res = await fetch(url, { headers: { "User-Agent": "job-watcher-probe" } });
    if (!res.ok) { failed.push(`${company} (${ats}:${token}) HTTP ${res.status}`); continue; }
    const jobs = normalise(ats, await res.json());
    const swe = jobs.filter(j => include.test(j.title) && !exclude.test(j.title));
    const mine = swe.filter(j => region.test(j.loc));
    ok.push({ company, ats, token, total: jobs.length, swe: swe.length, mine: mine.length,
      example: (mine[0] ?? swe[0]) ? `${(mine[0] ?? swe[0]).title} — ${(mine[0] ?? swe[0]).loc}` : "" });
  } catch (e) { failed.push(`${company} (${ats}:${token}) ${e.message}`); }
}

console.log(`Checked ${new Date().toISOString()}\n`);
console.log("| Company | ATS | Token | Open jobs | SWE roles | Open to my region | Example |");
console.log("|---|---|---|---|---|---|---|");
for (const r of ok.sort((a, b) => b.mine - a.mine))
  console.log(`| ${r.company} | ${r.ats} | ${r.token} | ${r.total} | ${r.swe} | ${r.mine} | ${r.example.replace(/\|/g, "/")} |`);
console.log(`\nFailed (${failed.length}):`);
for (const f of failed) console.log(`- ${f}`);
