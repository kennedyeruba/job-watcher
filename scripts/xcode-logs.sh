#!/bin/bash
# Run by the JobWatcher scheme's pre- and post-actions, so building or testing in Xcode leaves
# its output in <repo>/.logs/ for the coding agent to read:
#   .logs/xcode-build.log         the full build log, as text from Xcode's activity log
#   .logs/xcode-build-issues.log  only the error and warning lines from it
#   .logs/xcode-test.log          the test summary and per-test results (Product > Test)
# Xcode finishes writing its logs after the post-action starts, so `collect` starts a
# background waiter and returns straight away; the files appear seconds (build) to a few
# minutes (test) later.
#
# Usage: xcode-logs.sh start|collect build|test
set -u

mode="${1:?usage: xcode-logs.sh start|collect|wait build|test}"
kind="${2:?usage: xcode-logs.sh start|collect|wait build|test}"
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
logs="$repo/.logs"
marker="$logs/.xcode-$kind-started"
mkdir -p "$logs"

derived_data() {
    if [[ -n "${BUILD_DIR:-}" ]]; then
        echo "${BUILD_DIR%%/Build/Products*}"
    else
        ls -dt "$HOME"/Library/Developer/Xcode/DerivedData/JobWatcher-* 2>/dev/null | head -1
    fi
}

# Newest entry in $1 matching $2 that is newer than the marker, or nothing.
newest_since_marker() {
    find "$1" -maxdepth 1 -name "$2" -newer "$marker" -print0 2>/dev/null \
        | xargs -0 ls -dt 2>/dev/null | head -1
}

# Waits up to 3 minutes for $1/$2 to appear and stop growing; prints its path.
wait_for() {
    local dir="$1" pattern="$2" found="" size="" last=""
    for _ in $(seq 1 90); do
        found="$(newest_since_marker "$dir" "$pattern")"
        if [[ -n "$found" ]]; then
            size="$(du -sk "$found" | cut -f1)"
            [[ "$size" == "$last" ]] && { echo "$found"; return 0; }
            last="$size"
        fi
        sleep 2
    done
    return 1
}

collect_build_log() {
    local derived="$1" log
    if ! log="$(wait_for "$derived/Logs/Build" '*.xcactivitylog')"; then
        echo "No new build log appeared in $derived/Logs/Build" >"$logs/xcode-build.log"
        return
    fi
    {
        echo "# From $log"
        gunzip -c "$log" | LC_ALL=C tr -c '[:print:]\t\n' '\n' | LC_ALL=C grep -v '^.\{0,3\}$'
    } >"$logs/xcode-build.log"
    LC_ALL=C grep -E '(error|warning): ' "$logs/xcode-build.log" | sort -u >"$logs/xcode-build-issues.log"
}

collect_test_results() {
    local derived="$1" result
    if ! result="$(wait_for "$derived/Logs/Test" '*.xcresult')"; then
        echo "No new test result appeared in $derived/Logs/Test" >"$logs/xcode-test.log"
        return
    fi
    sleep 3
    {
        echo "# From $result"
        echo "## Summary"
        xcrun xcresulttool get test-results summary --path "$result" 2>&1 | grep -v '^Warning: unknown environment variable'
        echo
        echo "## Tests"
        xcrun xcresulttool get test-results tests --path "$result" 2>&1 | grep -v '^Warning: unknown environment variable'
    } >"$logs/xcode-test.log"
}

case "$mode" in
start)
    touch "$marker"
    echo "Xcode $kind started $(date); results follow when it finishes." >"$logs/xcode-$kind.log"
    ;;
collect)
    [[ -f "$marker" ]] || touch "$marker"
    nohup /bin/bash "${BASH_SOURCE[0]}" wait "$kind" "$(derived_data)" >"$logs/.xcode-$kind-collector.out" 2>&1 &
    disown
    ;;
wait)
    derived="${3:-$(derived_data)}"
    collect_build_log "$derived"
    if [[ "$kind" == test ]]; then
        collect_test_results "$derived"
    fi
    ;;
*)
    echo "unknown mode: $mode" >&2
    exit 2
    ;;
esac
exit 0
