#!/usr/bin/env bash
set -eu

test_output=$(mktemp "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/shotmap-swift-ci.XXXXXX")
trap 'rm -f -- "$test_output"' EXIT

if swift test >"$test_output" 2>&1; then
    # XCTest prints a summary for each suite. Keep only the final total.
    awk '/^[[:space:]]*Executed [0-9]+ tests?,/ { summary = $0 }
         END { if (summary != "") print summary; else print "Swift tests passed." }' "$test_output"
else
    test_status=$?
    printf 'Swift tests failed (exit %s). Reproduce locally with swift test for the full output.\n' "$test_status"
    # Keep test identifiers and source locations without file contents or full paths.
    awk '
      count < 12 && /^Test Case / && / failed \(/ {
        sub(/ failed \(.*/, " failed.")
        print
        count++
      }
      count < 12 && /^[^[:space:]]+\.swift:[0-9]+:[0-9]+: error:/ {
        message = $0
        sub(/^.*\//, "", message)
        if (length(message) > 220) message = substr(message, 1, 220)
        print message
        count++
      }
    ' "$test_output"
    exit "$test_status"
fi
