#!/usr/bin/env python3
"""Overlays the no-cooling and fan heat tests  ->  thermal_compare.png
Needs thermal_log_nofan.csv and thermal_log_fan.csv in the same folder.
Run from inside pi_package:   python3 compare_thermal.py"""
import csv, os, sys
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

RUNS = [("No cooling", "thermal_log_nofan.csv", "tab:red"),
        ("Table fan", "thermal_log_fan.csv", "tab:green")]

def load(fn):
    t, temp, clk = [], [], []
    with open(fn) as f:
        for r in csv.DictReader(f):
            t.append(float(r["seconds"])); temp.append(float(r["temp_C"])); clk.append(float(r["arm_clock_MHz"]))
    return t, temp, clk

for _, fn, _ in RUNS:
    if not os.path.isfile(fn):
        sys.exit("Missing file: %s  (copy thermal_log.csv to that name after each test)" % fn)

fig, (a1, a2) = plt.subplots(2, 1, figsize=(7.5, 6), sharex=True)
for label, fn, col in RUNS:
    t, temp, clk = load(fn)
    a1.plot(t, temp, color=col, label=label)
    a2.plot(t, clk, color=col, label=label)
    last = [c for tt, c in zip(t, clk) if tt >= t[-1] - 120]
    print("%-10s start %.1f C | max %.1f C | mean clock in last 2 min %.0f MHz | min clock %.0f MHz"
          % (label, temp[0], max(temp), sum(last) / len(last), min(clk)))
a1.set_ylabel("Temperature (deg C)"); a1.legend(); a1.grid(alpha=0.3)
a2.set_ylabel("CPU clock (MHz)"); a2.set_xlabel("Time (s)"); a2.set_ylim(0, 2600); a2.grid(alpha=0.3)
a1.set_title("Raspberry Pi 5, sustained CNN load (100% duty)")
fig.tight_layout()
fig.savefig("thermal_compare.png", dpi=150)
print("Saved thermal_compare.png")
