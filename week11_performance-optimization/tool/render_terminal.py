"""Ubah output terminal nyata menjadi screenshot PNG.

Dipakai untuk melampirkan bukti `flutter analyze`, `flutter test`, dan
informasi environment tanpa meng-crop screenshot desktop.
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
WIDTH = 1280
LINE_HEIGHT = 24
PADDING = 24
BG = (30, 30, 30)
TITLE_BG = (45, 45, 45)
FG = (212, 212, 212)
GREEN = (78, 201, 124)
CYAN = (86, 182, 194)

font_path = Path(r"C:\Windows\Fonts\consola.ttf")
font = ImageFont.truetype(str(font_path), 16)
title_font = ImageFont.truetype(str(font_path), 17)


def render(source: Path, out: Path, title: str, highlight: str) -> None:
    lines = source.read_text(encoding="utf-8", errors="replace").splitlines()
    height = PADDING * 2 + LINE_HEIGHT * (len(lines) + 1) + 20
    img = Image.new("RGB", (WIDTH, height), BG)
    draw = ImageDraw.Draw(img)
    draw.rectangle((0, 0, WIDTH, 38), fill=TITLE_BG)
    for i, color in enumerate([(255, 95, 86), (255, 189, 46), (39, 201, 63)]):
        draw.ellipse((18 + i * 24, 13, 32 + i * 24, 27), fill=color)
    draw.text((110, 9), title, font=title_font, fill=(235, 235, 235))
    y = 52
    for line in lines:
        color = GREEN if highlight in line else (CYAN if line.startswith("$ ") else FG)
        draw.text((PADDING, y), line, font=font, fill=color)
        y += LINE_HEIGHT
    out.parent.mkdir(parents=True, exist_ok=True)
    img.save(out)
    print(f"saved {out}")


render(
    ROOT / "docs" / "metrics" / "analyze-output.txt",
    ROOT / "screenshots" / "analyze.png",
    "flutter analyze  -  week11_performance",
    "No issues found!",
)
render(
    ROOT / "docs" / "metrics" / "test-output.txt",
    ROOT / "screenshots" / "test.png",
    "flutter test  -  week11_performance",
    "All tests passed!",
)
render(
    ROOT / "docs" / "metrics" / "environment.txt",
    ROOT / "screenshots" / "environment.png",
    "Flutter environment & device (bukti tidak ada emulator Android)",
    "No emulators available",
)
render(
    ROOT / "docs" / "metrics" / "profile-run.txt",
    ROOT / "screenshots" / "profiling-run.png",
    "Menjalankan profiling before & after (build web profile + capture)",
    "PERF_SCENARIO_DONE",
)