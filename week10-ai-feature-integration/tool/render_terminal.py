"""Render output terminal Week 10 menjadi screenshot PNG.

Sumber: docs/metrics/analyze-output.txt, format-output.txt, test-output.txt.
Output: screenshots/07-analyze.png, 08-format.png, 09-test.png.

Pola sama dengan tool/render_terminal.py di Week 11: yang dirender adalah
output nyata dari terminal, bukan gambar yang dibuat manual.
"""
from __future__ import annotations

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

FONT_DIR = Path(r"C:\Windows\Fonts")
font = ImageFont.truetype(str(FONT_DIR / "consola.ttf"), 16)
title_font = ImageFont.truetype(str(FONT_DIR / "consola.ttf"), 17)


def render(source: Path, out: Path, title: str, highlight: str) -> None:
    raw = source.read_text(encoding="utf-8", errors="replace").splitlines()
    # Path absolut panjang membuat baris terpotong di kanvas 1280 px. Ganti
    # prefix direktori proyek (Windows maupun gaya forward-slash dari Dart
    # test) dengan nama folder saja agar tetap terbaca.
    prefixes = [
        str(ROOT) + "\\",
        str(ROOT).replace("\\", "/") + "/",
        str(ROOT),
    ]
    lines = []
    for line in raw:
        for prefix in prefixes:
            line = line.replace(prefix, "")
        lines.append(line)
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


def main() -> None:
    metrics = ROOT / "docs" / "metrics"
    shots = ROOT / "screenshots"
    render(
        metrics / "analyze-output.txt",
        shots / "07-analyze.png",
        "flutter analyze  -  week10_ai_feature_integration",
        "No issues found!",
    )
    render(
        metrics / "format-output.txt",
        shots / "08-format.png",
        "dart format --set-exit-if-changed .",
        "0 changed",
    )
    render(
        metrics / "test-output.txt",
        shots / "09-test.png",
        "flutter test  -  week10_ai_feature_integration",
        "All tests passed!",
    )


if __name__ == "__main__":
    main()
