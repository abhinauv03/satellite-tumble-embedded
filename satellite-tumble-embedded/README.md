# Embedded classification of satellite tumbling state from radar micro-Doppler

Code and measurement logs for the paper *"Onboard Space Domain Awareness: Real-Time ISAR Image
Reconstruction and Embedded AI Classification of Satellite Tumbling State"*.

A physics-based simulator generates radar echoes of a torque-free tumbling satellite. The echoes become
micro-Doppler spectrograms that a small CNN (24,723 learnable parameters) classifies as **Slow, Medium or Fast**
tumble. The network is exported as dependency-free C code with MATLAB Coder and benchmarked on a
Raspberry Pi 5, together with range-Doppler ISAR image formation.

**All data are simulated.** No measured radar data were used, and the Raspberry Pi 5 is a development board,
not a space-qualified processor.

## Main results (from the paper)

| Quantity | Value |
|---|---|
| Test accuracy, 900 images (SNR -42 to -18 dB) | 61.0% overall; 34.4, 40.0, 56.1, 86.7, 87.8% at -42, -36, -30, -24, -18 dB |
| C code on the Pi vs MATLAB | same class on 900/900 images, largest probability difference 5.4e-4 |
| CNN latency on the Pi (4 threads, median) | 1.79 ms per image (6.77 ms on one thread) |
| Raw I/Q to class, 150 s of data (median) | 21.7 ms |
| ISAR image, 4 s CPI | 32.0 ms |
| Board power, idle / load | 1.77 W / 5.09 W (Pi 5 PMIC rails; excludes conversion losses and USB devices) |
| Five-minute full-load test | bare board 86.2 C and throttled; with a table fan 68.1 C, no throttling |
| Dynamic-range compression | no measurable benefit |

## Folder structure

```
matlab/                      simulator, data set generation, CNN training, ISAR demo, export to the Pi
  radar_params_v2.m          every simulation and spectrogram setting
  tumble_los.m               torque-free tumbling (Euler equations) and line-of-sight ranges
  sim_target_v2.m            narrowband radar echo with panel flashes, fading, residual motion error, noise
  make_spectrogram_v2.m      echo to 128x128 spectrogram (symmetric-log Doppler axis)
  symlog_axis.m              Doppler value of every image row
  check_v2.m                 quick look at example spectrograms
  generate_dataset_v2.m      6,000 images + metadata, fixed random seed
  train_all_v2.m             trains the CNN for every compression setting, 3 seeds, picks the model on validation accuracy
  isar_demo.m                wideband echo and range-Doppler ISAR images
  export_to_pi.m             MATLAB Coder export (C code) + test files for the Pi
  export_iq_demo.m           raw I/Q recordings and reference scores for the end-to-end test on the Pi
  stage_A_idealised/         the first, idealised experiment (Stage A in the paper)
pi/                          programs that run on the Raspberry Pi
  main.c                     test program: accuracy, parity with MATLAB, latency, memory
  build.sh, build_lib.sh     compile the generated C code (program / shared library)
  run_tests.sh, stress_test.sh, final_pi_collect.sh   benchmarks, 5-minute thermal test, system information and power
  pipeline_pi.py, demo_pi.py raw I/Q -> spectrogram -> CNN, ISAR formation, viva demo
  plot_thermal.py, compare_thermal.py   thermal plots
figures/                     figures used in the paper
results/                     measurement logs (see results/README.md)
```

## Requirements
- MATLAB R2025b with Deep Learning Toolbox and MATLAB Coder (the simulator uses base MATLAB only).
- Raspberry Pi 5 with 64-bit Raspberry Pi OS (tested on Debian 13), `gcc`, `python3`, NumPy (matplotlib is optional).

## How to reproduce

**1. Data set and model (MATLAB, folder `matlab`)**
1. `check_v2` shows example spectrograms (about 10 s).
2. `generate_dataset_v2` creates `dataset_v2.mat`, `dataset_v2_metadata.csv` and a description file (10 to 20 min).
3. `train_all_v2` trains 5 compression settings x 3 seeds, saves `best_model_v2.mat` and the result figure (about 20 min).
4. `isar_demo` forms the ISAR images and saves `echo_demo.bin` for the Pi.

The images are not included in this repository (about 0.4 GB). The scripts regenerate them with `rng(42)`.
Results can differ slightly between MATLAB versions.

**2. Export (MATLAB)**
`export_to_pi` creates `pi_package.zip` (generated C code, 30 reference images, the 900 test images and MATLAB scores).
`export_iq_demo` creates `pi_extra.zip` (raw I/Q recordings and the ISAR echo).

**3. Raspberry Pi**
1. Unzip both packages into one folder (`pi_package`) and copy the files from `pi/` into it.
2. `bash build.sh` then `bash run_tests.sh` (accuracy, parity, latency).
3. `bash build_lib.sh` then `python3 pipeline_pi.py` (raw I/Q to class, ISAR timing).
4. `python3 demo_pi.py` and `python3 demo_pi.py --random 200` (demo).
5. `bash stress_test.sh` (5-minute full-load test; copy `thermal_log.csv` to `thermal_log_nofan.csv` or `thermal_log_fan.csv`, then use `plot_thermal.py` and `compare_thermal.py`).
6. `bash final_pi_collect.sh power` (system information, thread scaling, power).

## Stages of the paper's experiment
- **Stage A (idealised):** `matlab/stage_A_idealised`.
- **Stage B (realistic physics, SNR relative to the weak scatterers, -30 to 10 dB):** use the v2 files with `p.snr_levels = [-30 -20 -10 0 10]` in `radar_params_v2.m` and the noise line in `sim_target_v2.m` changed to `sigma2 = sum(a(2:end).^2) / 10^(snr_db/10);`.
- **Stage C (main experiment, SNR relative to the body echo, -42 to -18 dB):** the files as provided.

## Limitations
Simulated data only; one simulator family; the ISAR stage uses point scatterers, ideal motion compensation and the true rotation rate to set the CPI;
power is estimated from the Pi 5 PMIC; the fan result does not carry over to vacuum. See Section VII of the paper.

## Licence and citation
Code: MIT (`LICENSE`). Logs and figures: CC BY 4.0 (`LICENSE-data.md`). Citation details are in `CITATION.cff`.
