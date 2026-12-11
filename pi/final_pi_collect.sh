#!/bin/bash
# Final data collection on the Raspberry Pi before it is handed back.
# Run from inside the pi_package folder:
#     bash final_pi_collect.sh            (about 1 minute)
#     bash final_pi_collect.sh power      (adds a 1-minute power test)
# It writes pi_final_report.txt and packs every .txt / .csv / .png result into final_results_pi.zip
cd "$(dirname "$0")" || exit 1
OUT=pi_final_report.txt
: > "$OUT"
section() { echo | tee -a "$OUT"; echo "=== $1 ===" | tee -a "$OUT"; }

section "SYSTEM"
{
  echo "Model: $(tr -d '\0' < /proc/device-tree/model 2>/dev/null)"
  grep -E '^PRETTY_NAME=' /etc/os-release
  echo "Kernel: $(uname -srm)"
  lscpu | grep -E 'Model name|Architecture|^CPU\(s\)|CPU max MHz|CPU min MHz'
  free -h | head -2
  echo "gcc: $(gcc --version | head -1)"
  echo "python: $(python3 --version) | numpy $(python3 -c 'import numpy; print(numpy.__version__)' 2>/dev/null)"
  echo "firmware: $(vcgencmd version 2>/dev/null | head -2 | tr '\n' ' ')"
  echo "CPU governor: $(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor 2>/dev/null)"
  echo "Overclock lines in config.txt: $(grep -i -E 'arm_freq|over_voltage|force_turbo' /boot/firmware/config.txt 2>/dev/null || echo none)"
  echo "Root disk: $(df -h / | tail -1)"
  echo "Temperature now: $(vcgencmd measure_temp 2>/dev/null)"
} 2>&1 | tee -a "$OUT"

section "MODEL AND PROGRAM SIZE"
{
  ls -l libcnn.so tumble_cnn 2>/dev/null | awk '{print $5, "bytes", $9}'
  echo "Generated C code folder: $(du -sh codegen 2>/dev/null | cut -f1)"
  python3 - <<'PY'
import resource, subprocess
subprocess.run(["./tumble_cnn", "golden/img_01.bin"], stdout=subprocess.DEVNULL)
print("Peak memory of one classification (RSS): %.1f MiB" % (resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss / 1024))
PY
} 2>&1 | tee -a "$OUT"

section "LATENCY VS NUMBER OF CPU THREADS (900 test images each)"
for T in 1 2 4; do
  echo "--- OMP_NUM_THREADS=$T"
  OMP_NUM_THREADS=$T ./tumble_cnn . | grep -E "Latency|Throughput"
done 2>&1 | tee -a "$OUT"

section "DEMO OUTPUTS (saved to demo_output_final.txt and demo_random_200.txt)"
python3 demo_pi.py > demo_output_final.txt 2>&1
python3 demo_pi.py --random 200 > demo_random_200.txt 2>&1
grep -E "DECISION|Total|ISAR image" demo_output_final.txt | tee -a "$OUT"
grep -E "Correct:" demo_random_200.txt | tee -a "$OUT"

if [ "$1" = "power" ]; then
  section "POWER (board rails from the Pi 5 PMIC; excludes conversion losses and USB devices)"
  read_power() {
    vcgencmd pmic_read_adc 2>/dev/null | awk '
      { split($0, a, "="); split(a[1], b, " "); name = b[1]; v = a[2]; sub(/[AV]$/, "", v);
        if (name ~ /_A$/) { I[substr(name, 1, length(name)-2)] = v }
        else if (name ~ /_V$/) { V[substr(name, 1, length(name)-2)] = v } }
      END { p = 0; for (k in I) if (k in V) p += I[k] * V[k]; printf "%.3f\n", p }'
  }
  sample_to() {   # $1 = seconds, $2 = output file
    : > "$2"; local end=$(( $(date +%s) + $1 ))
    while [ "$(date +%s)" -lt "$end" ]; do read_power >> "$2"; sleep 1; done
  }
  mean_of() { awk '{ s += $1; n++ } END { if (n) printf "%.2f", s / n; else print "n/a" }' "$1"; }
  {
    echo "Measuring idle power for 20 s (do not touch the Pi) ..."
    sample_to 20 power_idle.tmp
    echo "Measuring power under load for 40 s ..."
    : > runs.tmp
    T0=$(date +%s.%N)
    ( END=$(( $(date +%s) + 40 )); while [ "$(date +%s)" -lt "$END" ]; do ./tumble_cnn . > /dev/null; echo x >> runs.tmp; done ) &
    sample_to 40 power_load.tmp
    wait
    T1=$(date +%s.%N)
    RUNS=$(wc -l < runs.tmp)
    PI=$(mean_of power_idle.tmp); PL=$(mean_of power_load.tmp)
    awk -v pi="$PI" -v pl="$PL" -v r="$RUNS" -v t0="$T0" -v t1="$T1" 'BEGIN {
      dur = t1 - t0; img = r * 900;
      printf "Idle power          : %s W\n", pi;
      printf "Power under load    : %s W\n", pl;
      printf "Images in %.0f s     : %d (%.0f images/s)\n", dur, img, img / dur;
      printf "Energy per image    : %.2f mJ total, %.2f mJ above idle\n", pl * dur / img * 1000, (pl - pi) * dur / img * 1000 }'
  } 2>&1 | tee -a "$OUT"
  rm -f power_idle.tmp power_load.tmp runs.tmp
fi

section "PACKING"
python3 -m zipfile -c final_results_pi.zip *.txt *.csv *.png
ls -lh final_results_pi.zip | tee -a "$OUT"
echo
echo "DONE. Upload final_results_pi.zip to Google Drive before handing the Pi back."
