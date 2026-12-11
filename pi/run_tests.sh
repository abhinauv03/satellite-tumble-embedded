#!/bin/bash
# Runs the parity check, the full 900-image test and the temperature checks.
# Run from inside the pi_package folder:   bash run_tests.sh
cd "$(dirname "$0")" || exit 1
OUT=pi_results.txt
{
echo "=== Date: $(date)"
echo "=== Pi model: $(tr -d '\0' < /proc/device-tree/model)"
echo "=== CPU cores: $(nproc)"
echo "=== Before: $(vcgencmd measure_temp) | $(vcgencmd get_throttled) | $(vcgencmd measure_clock arm)"
echo
echo "=== Single golden image ==="
./tumble_cnn golden/img_01.bin
echo "MATLAB reference (file, true_class, score_slow, score_medium, score_fast):"
sed -n '2p' golden_scores.csv
echo
echo "=== Full test (900 images) ==="
./tumble_cnn .
echo
echo "=== After: $(vcgencmd measure_temp) | $(vcgencmd get_throttled) | $(vcgencmd measure_clock arm)"
} 2>&1 | tee "$OUT"
echo
echo "Results also saved in $(pwd)/$OUT"
