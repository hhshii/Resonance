#!/usr/bin/env python3
"""Generate framed, localized App Store 13-inch iPad promo screenshots (2048x2732 RGB PNG)."""

import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import make_appstore_screenshots  # noqa: E402

if __name__ == "__main__":
    raise SystemExit(make_appstore_screenshots.main(default_device="ipad"))
