"""Poster charts for GES 4080 final project: coverage curve and per-cluster drive times.
Run from this folder:  python make_charts.py   (needs pandas, numpy, matplotlib)
"""
import pandas as pd, numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib import font_manager as fm

import os
HERE = os.path.dirname(os.path.abspath(__file__))
R = os.path.join(HERE, "..", "results") + os.sep   # result CSVs from ArcGIS Pro
OUT = os.path.join(HERE, "..", "maps") + os.sep    # charts are saved next to the map exports
# Calibri on Windows; Carlito (metric-compatible) if Calibri is not installed
names = {f.name for f in fm.fontManager.ttflist}
plt.rcParams["font.family"] = "Calibri" if "Calibri" in names else "Carlito"

IVORY="#F7F1E3"; CHAR="#2B2A28"; RUST="#C65D2E"; PLUM="#5A3D5C"
GRID="#E5E1D8"; MID="#8A8378"; SAND="#E8D7B7"
N = 523

fire = pd.read_csv(R+"fire_curve_counts.csv", encoding="utf-8-sig")
ed   = pd.read_csv(R+"ed6_curve_counts.csv", encoding="utf-8-sig")
for d in (fire, ed):
    d["min"] = d["ToBreak"].astype(int)
    d["pct"] = d["FREQUENCY"]/N*100

def style(ax):
    ax.set_facecolor(IVORY)
    for s in ("top","right"):
        ax.spines[s].set_visible(False)
    for s in ("left","bottom"):
        ax.spines[s].set_color(MID); ax.spines[s].set_linewidth(1.2)
    ax.tick_params(colors=CHAR, labelsize=15, length=4, color=MID)

# ---------- Chart 1: coverage curve ----------
fig, ax = plt.subplots(figsize=(8, 6.2), dpi=300, facecolor=IVORY)
style(ax)
ax.set_ylim(0, 108); ax.set_xlim(1.5, 12.6)
ax.set_yticks(range(0, 101, 20)); ax.set_xticks([2,3,4,5,6,7,8,9,10,12])
ax.yaxis.grid(True, color=GRID, lw=1); ax.set_axisbelow(True)
ax.set_yticklabels([f"{v}%" for v in range(0,101,20)])
# reference minutes
for m in (4,6,8):
    ax.axvline(m, color=MID, lw=1, ls=(0,(4,4)), zorder=1)
ax.plot(fire["min"], fire["pct"], color=PLUM, lw=3, marker="o", ms=8, mec=IVORY, mew=2, zorder=3)
ax.plot(ed["min"],   ed["pct"],   color=RUST, lw=3, marker="s", ms=8, mec=IVORY, mew=2, zorder=3)
# value labels at 4, 6, 8 (text in charcoal, not series colour)
def lab(d, m, dx, dy, ha):
    v = d.loc[d["min"]==m,"pct"].iloc[0]
    ax.text(m+dx, v+dy, f"{v:.0f}%", color=CHAR, fontsize=15, fontweight="bold", ha=ha, va="center", zorder=5)
lab(fire,4,-0.12,5.0,"right")
for m in (6,8):
    lab(fire, m, 0, 5.2, "center")
for m,(dx,dy) in {4:(0.15,-5),6:(0.15,-5),8:(0.15,-5.5)}.items():
    lab(ed, m, dx, dy, "left")
# series names directly labeled
ax.text(5.35, 89, "Fire stations (25)", color=PLUM, fontsize=17, fontweight="bold", ha="left", va="center",
        bbox=dict(facecolor=IVORY, edgecolor="none", pad=3), zorder=6)
ax.text(8.9, 46, "Hospital\nERs (6)", color=RUST, fontsize=17, fontweight="bold", ha="left", va="center", linespacing=1.0)
ax.set_xlabel("Drive time to nearest facility (minutes)", color=CHAR, fontsize=17, labelpad=8)
ax.set_ylabel("Share of the 523 clustered crashes\nwithin that drive time", color=CHAR, fontsize=17, labelpad=8)
fig.tight_layout()
fig.savefig(OUT+"fig_coverage_curve.png", facecolor=IVORY)
plt.close(fig)

# ---------- Chart 2: closest-facility time per cluster ----------
cf = pd.read_csv(R+"fire_closest_facility.csv", encoding="utf-8-sig")[["IncidentID","Total_DriveTime"]].rename(columns={"Total_DriveTime":"fire"})
ce = pd.read_csv(R+"ed6_closest_facility.csv", encoding="utf-8-sig")[["IncidentID","Total_DriveTime"]].rename(columns={"Total_DriveTime":"ed"})
pr = pd.read_csv(R+"min15_cluster_profile.csv", encoding="utf-8-sig")[["CLUSTER_ID","FREQUENCY"]].rename(columns={"CLUSTER_ID":"IncidentID","FREQUENCY":"n"})
d = cf.merge(ce, on="IncidentID").merge(pr, on="IncidentID").sort_values("ed", ascending=True).reset_index(drop=True)
print(d.round(2).to_string())
print("means: fire %.2f ed %.2f ; fire>4: %d ; ed>4: %d ; ed>8: %d ; fire max %.2f ed max %.2f" % (
    d.fire.mean(), d.ed.mean(), (d.fire>4).sum(), (d.ed>4).sum(), (d.ed>8).sum(), d.fire.max(), d.ed.max()))

fig, ax = plt.subplots(figsize=(8, 7.4), dpi=300, facecolor=IVORY)
style(ax)
y = np.arange(len(d))
ax.set_ylim(-0.8, len(d)-0.2); ax.set_xlim(0, 12)
ax.set_xticks(range(0,13,2))
ax.xaxis.grid(True, color=GRID, lw=1); ax.set_axisbelow(True)
for m,t in ((4,"4 min"),(8,"8 min")):
    ax.axvline(m, color=MID, lw=1, ls=(0,(4,4)), zorder=1)
    ax.text(m, len(d)-0.05, t, color=CHAR, fontsize=14, ha="center", va="bottom")
for yi,(f,e) in enumerate(zip(d.fire, d.ed)):
    ax.plot([f,e],[yi,yi], color=MID, lw=2, zorder=2, solid_capstyle="round")
ax.scatter(d.ed,   y, s=110, color=RUST, edgecolor=IVORY, linewidth=2, zorder=3, marker="s")
ax.scatter(d.fire, y, s=110, color=PLUM, edgecolor=IVORY, linewidth=2, zorder=4, marker="o")
ax.set_yticks(y)
ax.set_yticklabels([f"Cluster {int(i)}  (n = {int(n)})" for i,n in zip(d.IncidentID, d.n)], fontsize=14, color=CHAR)
for lbl,i in zip(ax.get_yticklabels(), d.IncidentID):
    if int(i) in (8,11): lbl.set_fontweight("bold")
ax.tick_params(axis="y", length=0)
ax.set_xlabel("Drive time from cluster center to nearest facility (minutes)", color=CHAR, fontsize=16, labelpad=8)
# legend (direct labels near top-left empty area)
ax.scatter([5.0],[0.35], s=110, color=PLUM, edgecolor=IVORY, linewidth=2, marker="o", zorder=4)
ax.text(5.35,0.35,"Fire station", color=CHAR, fontsize=15, va="center", bbox=dict(facecolor=IVORY, edgecolor="none", pad=3), zorder=6)
ax.scatter([5.0],[-0.35], s=110, color=RUST, edgecolor=IVORY, linewidth=2, marker="s", zorder=4)
ax.text(5.35,-0.35,"Hospital ER", color=CHAR, fontsize=15, va="center", bbox=dict(facecolor=IVORY, edgecolor="none", pad=3), zorder=6)
fig.tight_layout()
fig.savefig(OUT+"fig_cluster_drive_times.png", facecolor=IVORY)
plt.close(fig)
