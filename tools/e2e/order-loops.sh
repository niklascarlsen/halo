#!/bin/sh
# Brings up the window setups Halo has had trouble with, each in a test window of its own, and
# checks that Halo puts its windows in place and then leaves them be: `check-stack` is OK and
# Halo logged no order loop (`OrderLoop`). Ends back in the app that was in front, checked too
# (it may cover its windows with a child window).
#
# Needs the installed Halo running and a terminal with Screen Recording and Accessibility
# permission. Takes about 40 s: test windows come to the front and Mission Control opens once.
#
# Usage: tools/e2e/order-loops.sh
set -eu
cd "$(dirname "$0")/../.."

pgrep -x Halo >/dev/null || { echo "Halo is not running" >&2; exit 1; }
mkdir -p build/e2e
swiftc -O -o build/e2e/test-window tools/e2e/test-window.swift
front=$(lsappinfo info -only bundleid "$(lsappinfo front)" | sed -n 's/.*="\(.*\)"/\1/p')
start=$(date '+%Y-%m-%d %H:%M:%S')
failed=0

# Long enough for Halo to settle and then make more than OrderLoop.limit looks at the list at
# its idle rate of four a second.
settle=5

# Starts a test window with the given options, quitting after the given seconds, and brings
# it to the front.
test_window() {
    seconds=$1
    shift
    build/e2e/test-window --seconds "$seconds" "$@" &
    sleep 1
    osascript -e "tell application \"System Events\" to set frontmost of (first process whose unix id is $!) to true" >/dev/null
}

check() {
    if out=$(swift tools/e2e/check-stack.swift); then
        echo "ok   $1"
    else
        echo "FAIL $1"
        echo "$out" | sed 's/^/     /'
        failed=1
    fi
}

test_window $((settle + 2))
sleep "$settle"
check "a plain window in front"
wait

test_window $((settle + 2)) --child
sleep "$settle"
check "a window covered by a child window in front"
wait

test_window $((settle + 6))
sleep 1
open -a "Mission Control"
sleep 2
open -a "Mission Control"
sleep "$settle"
check "after Mission Control"
wait

if [ -n "$front" ]; then
    open -b "$front"
    sleep "$settle"
    check "back in $front"
fi

loops=$(/usr/bin/log show --start "$start" --style compact \
    --predicate 'subsystem == "com.niklascarlsen.halo" AND eventMessage BEGINSWITH "order loop"' |
    grep 'order loop' || true)
if [ -n "$loops" ]; then
    echo "FAIL order loops logged:"
    echo "$loops" | sed 's/^/     /'
    failed=1
else
    echo "ok   no order loops logged"
fi
exit "$failed"
