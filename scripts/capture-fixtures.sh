#!/bin/bash
# Saves real Source responses as test fixtures. The owner runs this on the Mac, because the
# coding agent's network can't reach the job boards:
#   scripts/capture-fixtures.sh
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
)

main() {
    local failed=0 entry name url tmp
    echo "Capturing ${#fixtures[@]} fixture(s) at $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    for entry in "${fixtures[@]}"; do
        name="${entry%%|*}"
        url="${entry#*|}"
        tmp="$(mktemp)"
        if curl -fsSL --max-time 60 -A "job-watcher-capture/0.1" -o "$tmp" "$url"; then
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
