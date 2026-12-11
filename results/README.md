# Measurement results

Copy the raw result files produced on the Raspberry Pi into this folder before publishing
(they are in `final_results_pi.zip`, which you saved to Google Drive):

- `pi_results.txt`            900-image accuracy, parity with MATLAB, latency, memory
- `pi_final_report.txt`       system information, thread scaling, memory, power
- `pipeline_results.txt`      raw I/Q to class timing and ISAR formation timing
- `thermal_log_nofan.csv`, `thermal_log_fan.csv`, `stress_summary_nofan.txt`, `stress_summary_fan.txt`
- `latency_log_nofan.txt`, `latency_log_fan.txt`
- `demo_output_final.txt`, `demo_random_200.txt`

From MATLAB (in the `matlab` folder): `ablation_runs_v2.csv` (per-seed accuracies) and `dataset_v2_metadata.csv`
(per-image tumble rate, tilt, geometry and SNR). Remove anything personal (user names, e-mail addresses) first.
