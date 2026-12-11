#!/bin/bash
# Sustained-load test: runs the 900-image test over and over for N seconds (default 300)
# while logging temperature, throttle flags and CPU clock every 5 s.
# Run from inside the pi_package folder:   bash stress_test.sh        (or: bash stress_test.sh 600)
cd "$(dirname "$0")" || exit 1
DURATION=${1:-300}
LOG=thermal_log.csv
LAT=latency_log.txt
echo "seconds,temp_C,throttled,arm_clock_MHz" > "$LOG"
: > "$LAT"
START=$(date +%s)
(
  while true; do
    T=$(vcgencmd measure_temp | sed "s/temp=//;s/'C//")
    TH=$(vcgencmd get_throttled | sed 's/throttled=//')
    F=$(vcgencmd measure_clock arm | awk -F= '{printf "%d", $2/1000000}')
    echo "$(( $(date +%s) - START )),$T,$TH,$F" >> "$LOG"
    sleep 5
  done
) &
LOGPID=$!
echo "Running for $DURATION s ... (do not close the window)"
END=$((START + DURATION))
RUNS=0
while [ "$(date +%s)" -lt "$END" ]; do
    ./tumble_cnn . | grep "Latency" >> "$LAT"
    RUNS=$((RUNS + 1))
done
kill $LOGPID 2>/dev/null
{
echo
echo "=== SUSTAINED LOAD SUMMARY ==="
echo "Completed $RUNS full runs ($((RUNS * 900)) images) in $DURATION s"
awk -F, 'NR>1 { if ($2+0 > mx) mx=$2+0; if ($3 != "0x0") th++; if (mn=="" || $4+0 < mn) mn=$4+0; if ($4+0 > mc) mc=$4+0; n++ }
  END { printf "Log samples: %d | max temp %.1f C | samples with throttle flags: %d | CPU clock %d-%d MHz\n", n, mx, th+0, mn, mc }' "$LOG"
echo "First run : $(head -1 "$LAT")"
echo "Last run  : $(tail -1 "$LAT")"
} | tee stress_summary.txt
