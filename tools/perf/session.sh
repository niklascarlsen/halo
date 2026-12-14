#!/bin/zsh
# Measures what Halo costs over a working session. Every 10 s it logs to a CSV the share of
# one CPU core Halo and WindowServer used since the last line, Halo's resident memory, the
# load average and the app in front. Whenever Halo used more than 5 % over an interval, it
# saves a stack sample of Halo (`sample`, 3 s) next to the CSV, to see where the time went.
# Ctrl-C stops it and prints the summary.
#
# Needs the installed Halo running. Use the Mac as usual meanwhile.
#
# Usage: tools/perf/session.sh <folder>      measure, writing <folder>/log.csv
#        tools/perf/session.sh --summary <log.csv>
set -eu
zmodload zsh/datetime

# Halo's CPU % over the session: mean, median, 95th percentile (linear between the two nearest
# values, as numpy's default) and highest, then WindowServer's mean and Halo's median memory.
summary() {
    local csv=$1
    local minutes=$(awk -F, 'NR == 2 { a = $1 } END { print a " " $1 }' "$csv" |
        { read -r first last
          # The first line covers the 10 s before it; 30 s more rounds to the minute.
          echo $(( ($(date -j -f %Y-%m-%dT%H:%M:%S "$last" +%s) -
                     $(date -j -f %Y-%m-%dT%H:%M:%S "$first" +%s) + 10 + 30) / 60 )); })
    local halo=$(tail -n +2 "$csv" | cut -d, -f2 | sort -n | awk '
        { v[NR] = $1; sum += $1 }
        END {
            at = 1 + 0.95 * (NR - 1); below = int(at)
            p95 = v[below] + (at - below) * (v[below + 1] - v[below])
            printf "mean %.1f %%, median %.1f %%, 95th percentile %.1f %%, highest %.1f %%",
                sum / NR, (v[int((NR + 1) / 2)] + v[int(NR / 2) + 1]) / 2, p95, v[NR]
        }')
    local server=$(tail -n +2 "$csv" | awk -F, '{ sum += $3 } END { printf "%.0f %%", sum / NR }')
    local memory=$(tail -n +2 "$csv" | cut -d, -f4 | sort -n | awk '
        { v[NR] = $1 } END { printf "%d MB", (v[int((NR + 1) / 2)] + v[int(NR / 2) + 1]) / 2 }')
    echo "$(( $(wc -l < "$csv") - 1 )) intervals over $minutes min"
    echo "Halo CPU (share of one core): $halo"
    echo "WindowServer CPU, mean: $server"
    echo "Halo resident memory, median: $memory"
}

if [[ ${1-} == --summary ]]; then
    summary "$2"
    exit
fi

out=${1:?usage: tools/perf/session.sh <folder>}
mkdir -p "$out"
csv=$out/log.csv
[[ -f $csv ]] || echo "time,halo_cpu_pct,windowserver_cpu_pct,halo_rss_mb,load1,front_app" >"$csv"
trap 'echo; summary "$csv"; exit' INT

# CPU time of a process in seconds, from `ps -o time=` ([hh:]mm:ss.cc).
cpu_seconds() {
    ps -o time= -p "$1" | awk -F'[:.]' '{
        if (NF == 4) print $1 * 3600 + $2 * 60 + $3 + $4 / 100
        else print $1 * 60 + $2 + $3 / 100
    }'
}

server=$(pgrep -x WindowServer)
previous_halo= previous_server= previous_time=
while true; do
    halo=$(pgrep -x Halo || true)
    if [[ -n $halo ]]; then
        h=$(cpu_seconds "$halo") s=$(cpu_seconds "$server") t=$EPOCHREALTIME
        if [[ -n $previous_halo ]]; then
            # Over the time that actually passed: a stack sample makes an interval longer.
            elapsed=$(( t - previous_time ))
            halo_pct=$(( (h - previous_halo) * 100 / elapsed ))
            server_pct=$(( (s - previous_server) * 100 / elapsed ))
            rss=$(( $(ps -o rss= -p "$halo") / 1024 ))
            load=$(sysctl -n vm.loadavg | awk '{ print $2 }')
            front=$(lsappinfo info -only name "$(lsappinfo front)" | head -1 | cut -d'"' -f2)
            printf "%s,%.2f,%.2f,%d,%s,%s\n" "$(date +%FT%T)" "$halo_pct" "$server_pct" \
                "$rss" "$load" "$front" >>"$csv"
            if (( halo_pct > 5 )); then
                sample "$halo" 3 -file "$out/spike-$(date +%H%M%S).txt" >/dev/null 2>&1
            fi
        fi
        previous_halo=$h previous_server=$s previous_time=$t
    else
        previous_halo=
    fi
    sleep 10
done
