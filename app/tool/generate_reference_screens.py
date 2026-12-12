#!/usr/bin/env python3
"""Package the Stitch HTML references without duplicating their embedded logo."""

from __future__ import annotations

import base64
import hashlib
import json
import re
from pathlib import Path


APP_ROOT = Path(__file__).resolve().parents[1]
DESIGN_ROOT = APP_ROOT / "stitch_yirfohealthqueue_design_system"
ASSET_ROOT = APP_ROOT / "assets"
IMAGE_PATTERN = re.compile(r"data:image/png;base64,([A-Za-z0-9+/=]+)")
IMAGE_PLACEHOLDER = "__YIRFO_REFERENCE_LOGO__"
SCREEN_IDS = {
    *(str(number) for number in range(1, 8)),
    *(f"a{number}" for number in range(1, 9)),
    *(f"d{number}" for number in range(1, 7)),
    *(f"m{number}" for number in range(1, 5)),
    *(f"p{number}" for number in range(1, 16)),
    *(f"r{number}" for number in range(1, 7)),
    *(f"s{number}" for number in range(1, 7)),
    *(f"sa{number}" for number in range(1, 7)),
}


def main() -> None:
    screens: dict[str, str] = {}
    logo: bytes | None = None

    for html_path in sorted(DESIGN_ROOT.glob("*/code.html")):
        folder = html_path.parent.name
        if folder.endswith("_clair"):
            theme = "light"
            screen_id = folder[: -len("_clair")]
        elif folder.endswith("_sombre"):
            theme = "dark"
            screen_id = folder[: -len("_sombre")]
        else:
            continue

        screen_id = screen_id.split("._", maxsplit=1)[0]
        if screen_id not in SCREEN_IDS:
            continue
        html = html_path.read_text(encoding="utf-8")
        html = re.sub(r"(?i)healthqueue", "Hqueue", html)
        html = re.sub(r"Yirfo\s+Hqueue", "YirfoHqueue", html)

        def replace_image(match: re.Match[str]) -> str:
            nonlocal logo
            image_data = base64.b64decode(match.group(1))
            if logo is None:
                logo = image_data
            elif hashlib.sha256(logo).digest() != hashlib.sha256(image_data).digest():
                raise ValueError(f"Different embedded logo found in {html_path}")
            return IMAGE_PLACEHOLDER

        html = IMAGE_PATTERN.sub(replace_image, html)
        key = f"{screen_id}:{theme}"
        if key in screens:
            raise ValueError(f"Duplicate reference screen: {key}")
        screens[key] = html

    expected = {f"{screen_id}:{theme}" for screen_id in SCREEN_IDS for theme in ("light", "dark")}
    if set(screens) != expected:
        missing = sorted(expected - set(screens))
        unexpected = sorted(set(screens) - expected)
        raise ValueError(f"Reference screen mismatch; missing={missing}, unexpected={unexpected}")
    if logo is None:
        raise ValueError("No embedded reference logo found")

    ASSET_ROOT.mkdir(parents=True, exist_ok=True)
    (ASSET_ROOT / "reference_logo.png").write_bytes(logo)
    manifest = json.dumps(screens, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    (ASSET_ROOT / "reference_screens.json").write_bytes(manifest)
    print(
        f"Packaged {len(screens)} reference screens "
        f"({len(manifest):,} bytes HTML bundle, {len(logo):,} bytes shared logo)."
    )


if __name__ == "__main__":
    main()
