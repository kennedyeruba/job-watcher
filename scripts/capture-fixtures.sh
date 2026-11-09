#!/bin/bash
# Saves real Source responses as test fixtures. The owner runs this on the Mac, because the
# coding agent's network can't reach the job boards:
#   scripts/capture-fixtures.sh           (every fixture)
#   scripts/capture-fixtures.sh hn        (only fixtures whose name contains "hn")
# Each response goes to WatcherCore/Tests/WatcherCoreTests/Fixtures/<name>. A failed download
# leaves any existing fixture untouched. Output is also written to .logs/capture.log.
set -uo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fixtures_dir="$repo/WatcherCore/Tests/WatcherCoreTests/Fixtures"
mkdir -p "$repo/.logs" "$fixtures_dir"

# <fixture file>|<Source URL>. Later tickets add a line per Source kind.
fixtures=(
    "greenhouse-canonical.json|https://boards-api.greenhouse.io/v1/boards/canonical/jobs"
    "lever-leverdemo.json|https://api.lever.co/v0/postings/leverdemo?mode=json"
    "lever-spotify.json|https://api.lever.co/v0/postings/spotify?mode=json"
    "ashby-supabase.json|https://api.ashbyhq.com/posting-api/job-board/supabase"
    "ashby-zapier.json|https://api.ashbyhq.com/posting-api/job-board/zapier"
    "ashby-duck-duck-go.json|https://api.ashbyhq.com/posting-api/job-board/duck-duck-go"
    "wwr-full-stack-programming.rss|https://weworkremotely.com/categories/remote-full-stack-programming-jobs.rss"
    "wwr-back-end-programming.rss|https://weworkremotely.com/categories/remote-back-end-programming-jobs.rss"
    "wwr-front-end-programming.rss|https://weworkremotely.com/categories/remote-front-end-programming-jobs.rss"
    "wwr-devops-sysadmin.rss|https://weworkremotely.com/categories/remote-devops-sysadmin-jobs.rss"
    "wwr-programming.rss|https://weworkremotely.com/categories/remote-programming-jobs.rss"
    "remoteok-dev.json|https://remoteok.com/api?tag=dev"
    "remotive-software-development.json|https://remotive.com/api/remote-jobs?category=software-development"
    "himalayas-ghana-engineer-1.json|https://himalayas.app/jobs/api/search?q=engineer&country=Ghana&sort=recent&page=1"
    "jobicy-engineering.json|https://jobicy.com/api/jobs?industry=engineering&count=100"
    # The latest Hacker News "Who is hiring?" thread, followed by scripts/capture-hn.py.
    "hn-whoishiring.json|hn"
)

only="${1:-}"

main() {
    local failed=0 entry name url tmp
    echo "Capturing ${only:+fixtures matching '$only' of }${#fixtures[@]} fixture(s) at $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    for entry in "${fixtures[@]}"; do
        name="${entry%%|*}"
        url="${entry#*|}"
        [[ -n "$only" && "$name" != *"$only"* ]] && continue
        tmp="$(mktemp)"
        if [[ "$url" == "hn" ]]; then
            if python3 "$repo/scripts/capture-hn.py" "$tmp"; then
                mv "$tmp" "$fixtures_dir/$name"
                echo "saved $name ($(wc -c <"$fixtures_dir/$name" | tr -d ' ') bytes)"
            else
                rm -f "$tmp"
                echo "FAILED $name"
                failed=1
            fi
        elif curl -fsSL --max-time 60 -A "job-watcher-capture/0.1" -o "$tmp" "$url"; then
            mv "$tmp" "$fixtures_dir/$name"
            echo "saved $name ($(wc -c <"$fixtures_dir/$name" | tr -d ' ') bytes) from $url"
        else
            rm -f "$tmp"
            echo "FAILED $name from $url"
            failed=1
        fi
    done
    return $failed
}

main 2>&1 | tee "$repo/.logs/capture.log"
exit "${PIPESTATUS[0]}"
