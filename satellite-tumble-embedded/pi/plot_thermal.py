#!/usr/bin/env python3
"""Draws temperature and CPU clock against time from thermal_log.csv  ->  thermal_plot.png
Run from inside pi_package:   python3 plot_thermal.py"""
import csv
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

t, temp, clk, flag = [], [], [], []
with open("thermal_log.csv") as f:
    for r in csv.DictReader(f):
        t.append(float(r["seconds"]))
        temp.append(float(r["temp_C"]))
        clk.append(float(r["arm_clock_MHz"]))
        flag.append(r["throttled"])

fig, ax = plt.subplots(figsize=(7.5, 4.2))
ax.plot(t, temp, "r-", label="Temperature")
ax.set_xlabel("Time (s)")
ax.set_ylabel("Temperature (deg C)", color="r")
ax2 = ax.twinx()
ax2.plot(t, clk, "b-", label="CPU clock")
ax2.set_ylabel("CPU clock (MHz)", color="b")
ax2.set_ylim(0, 2600)
plt.title("Raspberry Pi 5 under sustained CNN load (100% duty)")
fig.tight_layout()
fig.savefig("thermal_plot.png", dpi=150)

print("Samples: %d over %.0f s" % (len(t), t[-1]))
print("Start temp %.1f C | max temp %.1f C" % (temp[0], max(temp)))
drop = [i for i, c in enumerate(clk) if c < 2400]
if drop:
    i = drop[0]
    print("First clock drop below 2400 MHz at %.0f s (temp %.1f C); minimum clock %.0f MHz" % (t[i], temp[i], min(clk)))
else:
    print("Clock never dropped below 2400 MHz")
print("Distinct throttle flag values seen:", sorted(set(flag)))
print("Saved thermal_plot.png")
