"""Render each slide with headless Chrome into appstore/screenshots/ko as App Store-ready PNGs.

Run the studio first (npx next dev -p 3210 -H 127.0.0.1), then: python -I export.py
"""
import os
import subprocess
import sys
from pathlib import Path

from PIL import Image

WIDTH, HEIGHT = 1320, 2868
NAMES = ["01-hero", "02-camera-match", "03-capture", "04-day-photos", "05-setting", "06-premium"]
CHROME = os.environ.get("CHROME", r"C:\Program Files\Google\Chrome\Application\chrome.exe")
BASE = os.environ.get("STUDIO_URL", "http://127.0.0.1:3210/")
OUT = Path(__file__).resolve().parent.parent / "screenshots" / "ko"


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    for index, name in enumerate(NAMES):
        target = OUT / f"{name}-{WIDTH}x{HEIGHT}.png"
        subprocess.run([
            CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=1",
            f"--window-size={WIDTH},{HEIGHT}", "--virtual-time-budget=10000",
            f"--screenshot={target}", f"{BASE}?only={index}",
        ], check=True, capture_output=True)
        # App Store Connect rejects images with an alpha channel.
        with Image.open(target) as image:
            if image.size != (WIDTH, HEIGHT):
                print(f"{target.name}: unexpected size {image.size}", file=sys.stderr)
                return 1
            image.convert("RGB").save(target)
        print(target)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
