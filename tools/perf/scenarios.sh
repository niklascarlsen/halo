#!/bin/zsh
# Measures what Halo costs in a fixed set of situations, to compare runs on one Mac: a version
# against another, or before and after a change. Unlike session.sh it does not depend on what
# someone does or which apps they have: it opens test windows of its own and drives them.
#
# For each setup it restarts Halo with that setup and measures three phases: idle, switching
# between 6 test windows twice a second, and dragging one at 1000 pt/s. The setups: Halo not
# running, so what WindowServer does without it is known; windows and desktop dimmed; windows
# only; the test app never dimmed; the test app with the desktop picture behind its windows.
# Halo's settings are put back afterwards, also after Ctrl-C.
#
# Takes the screen for about 14 minutes: windows come to the front, the pointer moves and Halo
# restarts five times. Needs the installed Halo running and a terminal with Accessibility
# permission. Halo reads every window on screen, so compare runs with the same windows open.
#
# Usage: tools/perf/scenarios.sh <folder>   (writes results.csv and about.txt there)
# Phase lengths in seconds: IDLE=60 SWITCH=60 DRAG=30 tools/perf/scenarios.sh <folder>
set -eu
zmodload zsh/datetime
cd "${0:A:h}/../.."

out=${1:?usage: tools/perf/scenarios.sh <folder>}
idle=${IDLE:-60} switching=${SWITCH:-60} dragging=${DRAG:-30}
domain=com.niklascarlsen.halo
bench_id=com.niklascarlsen.halo.bench

halo=$(pgrep -x Halo) || { echo "Halo is not running" >&2; exit 1; }
app=${$(ps -o comm= -p $halo)%/Contents/MacOS/Halo}
server=$(pgrep -x WindowServer)
mkdir -p "$out" build/perf
swiftc -O -o build/perf/drive tools/perf/drive.swift
# A bundle, so the test windows belong to an app that can be chosen in Halo's settings.
bench=build/perf/HaloBench.app
mkdir -p $bench/Contents/MacOS
swiftc -O -o $bench/Contents/MacOS/test-window tools/e2e/test-window.swift
cat >$bench/Contents/Info.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>$bench_id</string>
<key>CFBundleName</key><string>Halo Bench</string>
<key>CFBundleExecutable</key><string>test-window</string>
<key>CFBundlePackageType</key><string>APPL</string>
</dict></plist>
PLIST

{
    echo "date: $(date +%FT%T)"
    echo "macOS: $(sw_vers -productVersion) ($(sw_vers -buildVersion))"
    echo "Halo: $(defaults read "$app/Contents/Info" CFBundleShortVersionString), $app, repository at $(git rev-parse --short HEAD)"
    echo "chip: $(sysctl -n machdep.cpu.brand_string)"
    system_profiler SPDisplaysDataType | sed -n 's/^ *Resolution: /screen: /p'
    echo "phases: idle ${idle} s, switching ${switching} s, dragging ${dragging} s"
} >"$out/about.txt"
echo "setup,phase,seconds,halo_cpu_pct,windowserver_cpu_pct,halo_rss_mb" >"$out/results.csv"

# Settings are read when Halo launches, so each setup restarts it; the settings it had are
# imported again at the end.
defaults export $domain "$out/settings-before.plist"
stop_halo() {
    pkill -x Halo || true
    # Until Launch Services lets go of it too: opening it earlier failed with error -600.
    while [[ -n $(lsappinfo find bundleid=$domain) ]]; do sleep 0.2; done
    halo=
}
restart_halo() {
    stop_halo
    defaults import $domain "$out/settings-before.plist"
    for key value in "$@"; do eval "defaults write $domain $key $value"; done
    open "$app"
    until halo=$(pgrep -x Halo); do sleep 0.2; done
}
windows=()
finish() {
    (( ${#windows} )) && kill $windows 2>/dev/null
    restart_halo
    echo "Halo's settings are back."
}
trap finish EXIT
trap 'exit 130' INT

for i in {0..5}; do
    $bench/Contents/MacOS/test-window --offset $(( i * 60 )) --seconds 3600 &
    windows+=($!)
done
sleep 2
[[ $(lsappinfo info -only bundleid $windows[1]) == *$bench_id* ]] ||
    { echo "the test windows have no app id" >&2; exit 1; }

# CPU time of a process in seconds, from `ps -o time=` ([hh:]mm:ss.cc).
cpu_seconds() {
    ps -o time= -p "$1" | awk -F'[:.]' '{
        if (NF == 4) print $1 * 3600 + $2 * 60 + $3 + $4 / 100
        else print $1 * 60 + $2 + $3 / 100
    }'
}

# Runs the command and logs the CPU Halo and WindowServer used meanwhile. With Halo not
# running, its columns stay empty in results.csv.
measure() {
    local setup=$1 phase=$2
    shift 2
    local h0=0 h1=0 s0=$(cpu_seconds $server) t0=$EPOCHREALTIME
    [[ -n $halo ]] && h0=$(cpu_seconds $halo)
    "$@"
    local s1=$(cpu_seconds $server) t1=$EPOCHREALTIME
    [[ -n $halo ]] && h1=$(cpu_seconds $halo)
    local elapsed=$(( t1 - t0 ))
    local server_pct=$(printf "%.2f" $(( (s1 - s0) * 100 / elapsed )))
    local halo_pct= rss= halo_text="off"
    if [[ -n $halo ]]; then
        halo_pct=$(printf "%.2f" $(( (h1 - h0) * 100 / elapsed )))
        rss=$(( $(ps -o rss= -p $halo) / 1024 ))
        halo_text=$(printf "%5.1f %%" $halo_pct)
    fi
    printf "%s,%s,%.0f,%s,%s,%s\n" "$setup" "$phase" $elapsed "$halo_pct" $server_pct "$rss" \
        >>"$out/results.csv"
    printf "%-20s %-10s Halo %7s   WindowServer %5.1f %%%s\n" \
        "$setup" "$phase" "$halo_text" $server_pct "${rss:+   $rss MB}"
}

run_phases() {
    local setup=$1
    build/perf/drive front $windows[1]
    # Halo settles, the frame loop slows to its idle rate.
    sleep 5
    measure "$setup" idle sleep $idle
    measure "$setup" switching build/perf/drive switch $switching 0.5 $windows
    measure "$setup" dragging build/perf/drive drag $dragging $windows[1]
}

run_setup() {
    local setup=$1
    shift
    restart_halo dimIntensity "-float 0.4" isEnabled "-bool true" "$@"
    run_phases "$setup"
}

none="-array" bench_only="-array $bench_id"
stop_halo
run_phases "Halo off"
run_setup "dim all" dimsDesktop "-bool true" undimmedApps $none backedApps $none
run_setup "dim windows only" dimsDesktop "-bool false" undimmedApps $none backedApps $none
run_setup "never dimmed" dimsDesktop "-bool true" undimmedApps $bench_only backedApps $none
run_setup "desktop picture" dimsDesktop "-bool true" undimmedApps $none backedApps $bench_only
echo "Results in $out/results.csv, the Mac and versions in $out/about.txt."
