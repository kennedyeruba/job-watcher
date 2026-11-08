#!/bin/bash
# Repo checks, run as the git pre-commit hook (.githooks/pre-commit) or by hand:
#   scripts/check.sh
# 1. Watcher core must not import SwiftUI, AppKit, UserNotifications or ServiceManagement,
#    and tests must avoid #expect patterns that don't compile. These are plain text checks,
#    so they run anywhere, including the agent's shell.
# 2. `swift test` in WatcherCore, when Swift is installed (on the Mac; not in the agent's shell).
# Output is also written to .logs/check.log.
set -uo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo" || exit 1
mkdir -p .logs

main() {
    local status=0
    local banned='SwiftUI|AppKit|UserNotifications|ServiceManagement'
    # Matches `import X`, `@preconcurrency import X`, `import struct X.Y` and the like.
    local pattern="^[[:space:]]*(@[A-Za-z_]+[[:space:]]+)*import[[:space:]]+((typealias|struct|class|enum|protocol|let|var|func)[[:space:]]+)?($banned)([^A-Za-z0-9_]|\$)"

    local hits rc
    hits="$(grep -rEn --include='*.swift' "$pattern" WatcherCore/Sources)"
    rc=$?
    if [[ $rc -eq 0 ]]; then
        echo "FAIL: Watcher core must not import SwiftUI, AppKit, UserNotifications or ServiceManagement:"
        echo "$hits"
        status=1
    elif [[ $rc -eq 1 ]]; then
        echo "ok: Watcher core imports none of SwiftUI, AppKit, UserNotifications, ServiceManagement"
    else
        echo "FAIL: couldn't search WatcherCore/Sources"
        status=1
    fi

    # Swift Testing's #expect/#require expand a checked call that takes a key path, or an
    # awaited negation, into code that doesn't compile. Write a closure ({ $0.x }) or compare
    # with == false instead.
    local macro_hits
    macro_hits="$(grep -rEn --include='*.swift' '#(expect|require)\(' WatcherCore/Tests \
        | grep -E '(\(|: )\\\.[A-Za-z0-9_.]+\)(\)|, "[^"]*"\))[[:space:]]*$|await !')"
    if [[ -n "$macro_hits" ]]; then
        echo "FAIL: #expect/#require with a key-path argument or 'await !' won't compile:"
        echo "$macro_hits"
        status=1
    else
        echo "ok: no #expect/#require patterns that fail to compile"
    fi

    if command -v swift >/dev/null 2>&1; then
        echo "Running swift test in WatcherCore…"
        if (cd WatcherCore && swift test); then
            echo "ok: swift test passed"
        else
            echo "FAIL: swift test"
            status=1
        fi
    else
        echo "skip: swift isn't installed here, so swift test didn't run"
    fi

    return $status
}

main 2>&1 | tee .logs/check.log
exit "${PIPESTATUS[0]}"
