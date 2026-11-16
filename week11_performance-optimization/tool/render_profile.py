"""Render metrik profiling menjadi screenshot grafik.

Sumber data: docs/metrics/<label>-metrics.json yang dihasilkan oleh
tool/capture_profile.js (FrameTiming dari Flutter + metrik heap CDP).

Hasil:
  screenshots/<label>-profile.png     -> frame timeline steady state
  screenshots/<label>-cold-start.png  -> frame timeline cold start
  screenshots/<label>-memory.png      -> heap sebelum/sesudah 5x navigasi
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
from matplotlib.patches import Patch  # noqa: E402
import numpy as np  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
label = sys.argv[1] if len(sys.argv) > 1 else "before"
data = json.loads((ROOT / "docs" / "metrics" / f"{label}-metrics.json").read_text(encoding="utf-8"))


def render_chart(profile: dict, phase_label: str, out_name: str) -> None:
    samples = profile.get("samples", [])
    if not samples:
        print(f"skip {out_name}: no samples")
        return
    build = np.array([s["build"] for s in samples], dtype=float)
    raster = np.array([s["raster"] for s in samples], dtype=float)
    frames = np.arange(1, len(samples) + 1)

    fig, (ax, ax2) = plt.subplots(
        2,
        1,
        figsize=(13, 7.2),
        dpi=130,
        gridspec_kw={"height_ratios": [3.2, 1]},
    )
    fig.patch.set_facecolor("#f5f6fa")
    for axis in (ax, ax2):
        axis.set_facecolor("#ffffff")

    slowest = np.maximum(build, raster)
    colors = np.where(
        slowest > 33.34, "#d32f2f", np.where(slowest > 16.67, "#f9a825", "#2e7d32")
    )
    ax.bar(frames, build, color=colors, width=0.82, label="UI build", zorder=2)
    ax.bar(
        frames,
        raster,
        bottom=build,
        color="#1e88e5",
        width=0.82,
        alpha=0.85,
        label="Raster",
        zorder=2,
    )
    ax.axhline(16.67, color="#f9a825", linestyle="--", linewidth=1.2, zorder=3)
    ax.axhline(33.34, color="#d32f2f", linestyle="--", linewidth=1.2, zorder=3)
    ax.text(1.2, 18.5, "16.7 ms (60 fps)", va="bottom", fontsize=8, color="#8d6e00")
    ax.text(1.2, 36.5, "33.3 ms (jank berat)", va="bottom", fontsize=8, color="#b71c1c")
    ax.set_xlim(0.3, len(samples) + 1.5)
    ax.set_ylabel("Durasi per frame (ms)")
    ax.set_xlabel("Nomor frame (sumbu waktu skenario)")
    ax.set_title(
        f"Flutter Frame Timeline - {label.upper()} ({phase_label})\n"
        f"{profile['frame_count']} frame | avg build {profile['avg_build_ms']} ms | "
        f"avg raster {profile['avg_raster_ms']} ms | "
        f"jank {profile['jank_frames']} "
        f"({profile['red_frames']} merah, {profile['yellow_frames']} kuning)",
        fontsize=11,
    )
    ax.grid(axis="y", color="#e0e0e0", linewidth=0.6, zorder=0)
    ax.legend(
        handles=[
            Patch(color="#2e7d32", label="frame hijau (<16.7 ms)"),
            Patch(color="#f9a825", label="frame kuning (16.7-33.3 ms)"),
            Patch(color="#d32f2f", label="frame merah (>33.3 ms)"),
            Patch(color="#1e88e5", label="raster thread"),
        ],
        loc="upper right",
        fontsize=8,
        ncol=2,
    )

    thresholds = [0, 16.67, 33.34, 50, 100, 250, max(300, float(slowest.max()) + 1)]
    hist, edges = np.histogram(slowest, bins=thresholds)
    bars = ax2.bar(
        range(len(hist)),
        hist,
        color=["#2e7d32", "#f9a825", "#ff7043", "#d32f2f", "#b71c1c", "#7f0000", "#4a0000"][
            : len(hist)
        ],
        width=0.7,
    )
    ax2.set_xticks(range(len(hist)))
    ax2.set_xticklabels(
        [f"{edges[i]:.0f}-{edges[i+1]:.0f}" for i in range(len(hist))], fontsize=8
    )
    ax2.set_ylabel("Jumlah frame")
    ax2.set_xlabel("Rentang frame time (ms)")
    ax2.set_title("Distribusi frame time (build/raster terberat)", fontsize=10)
    ax2.grid(axis="y", color="#e0e0e0", linewidth=0.6, zorder=0)
    for rect, value in zip(bars, hist):
        if value:
            ax2.text(
                rect.get_x() + rect.get_width() / 2,
                value + 0.2,
                str(int(value)),
                ha="center",
                fontsize=8,
            )
    ax2.set_ylim(0, max(1, hist.max()) * 1.25)

    fig.tight_layout()
    out = ROOT / "screenshots" / out_name
    fig.savefig(out, facecolor=fig.get_facecolor())
    plt.close(fig)
    print(f"saved {out}")


render_chart(data["profile"], "STEADY STATE", f"{label}-profile.png")
if "coldStart" in data:
    render_chart(data["coldStart"], "COLD START", f"{label}-cold-start.png")

metrics = data.get("metrics", {})
before = metrics.get("memoryBeforeNav", {}).get("JSHeapUsedSize", 0) / (1024 * 1024)
after = metrics.get("memoryAfterNav", {}).get("JSHeapUsedSize", 0) / (1024 * 1024)
first = metrics.get("beforeScroll", {}).get("JSHeapUsedSize", 0) / (1024 * 1024)
if before or after:
    fig, ax = plt.subplots(figsize=(7.5, 4.4), dpi=130)
    fig.patch.set_facecolor("#f5f6fa")
    ax.set_facecolor("#ffffff")
    labels = [
        "Setelah daftar\ndibuka",
        "Sebelum 5x\nnavigasi (GC)",
        "Sesudah 5x\nnavigasi (GC)",
    ]
    values = [first, before, after]
    bars = ax.bar(labels, values, color=["#64b5f6", "#1e88e5", "#d32f2f"], width=0.55)
    for rect, value in zip(bars, values):
        ax.text(
            rect.get_x() + rect.get_width() / 2,
            value + 3,
            f"{value:.1f} MB",
            ha="center",
            fontsize=10,
            fontweight="bold",
        )
    growth = after - before
    ax.set_ylabel("JS heap used (MB)")
    ax.set_title(
        f"Memory - {label.upper()} (CDP Performance.getMetrics, setelah GC)\n"
        f"Pertumbuhan 5x navigasi: {growth:+.1f} MB",
        fontsize=11,
    )
    ax.grid(axis="y", color="#e0e0e0", linewidth=0.6)
    ax.set_ylim(0, max(values) * 1.2 if max(values) else 1)
    fig.tight_layout()
    out = ROOT / "screenshots" / f"{label}-memory.png"
    fig.savefig(out, facecolor=fig.get_facecolor())
    plt.close(fig)
    print(f"saved {out}")