#!/usr/bin/env python3
"""Rebuild AppIcon.appiconset variants (Default, Dark, Tinted) from master 1024px Resonance.png.

Uses macOS built-in Swift/CoreImage (zero third-party dependencies).
"""
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parent.parent
APPICONSET = ROOT / "Resonance/Assets.xcassets/AppIcon.appiconset"
MASTER = APPICONSET / "Resonance.png"
TINTED = APPICONSET / "Resonance-Tinted.png"

SWIFT_SCRIPT = r"""
import AppKit
import CoreImage

let args = CommandLine.arguments
let srcURL = URL(fileURLWithPath: args[1])
let dstURL = URL(fileURLWithPath: args[2])
guard let src = CIImage(contentsOf: srcURL) else { fatalError("Cannot load master icon") }
let ctx = CIContext(options: [.workingColorSpace: CGColorSpace(name: CGColorSpace.sRGB)!])
let tinted = src
    .applyingFilter("CIColorControls", parameters: [
        kCIInputSaturationKey: 0.0,
        kCIInputContrastKey: 1.22,
        kCIInputBrightnessKey: 0.04
    ])
    .cropped(to: CGRect(x: 0, y: 0, width: 1024, height: 1024))
guard let cg = ctx.createCGImage(tinted, from: CGRect(x: 0, y: 0, width: 1024, height: 1024),
                                 format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!) else {
    fatalError("CGImage render failed")
}
let rgbCtx = CGContext(
    data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
    space: CGColorSpace(name: CGColorSpace.sRGB)!,
    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
)!
rgbCtx.draw(cg, in: CGRect(x: 0, y: 0, width: 1024, height: 1024))
let png = NSBitmapImageRep(cgImage: rgbCtx.makeImage()!).representation(using: .png, properties: [:])!
try! png.write(to: dstURL)
"""

CONTENTS = {
    "images": [
        {"filename": "Resonance.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"},
        {
            "appearances": [{"appearance": "luminosity", "value": "dark"}],
            "filename": "Resonance.png",
            "idiom": "universal",
            "platform": "ios",
            "size": "1024x1024",
        },
        {
            "appearances": [{"appearance": "luminosity", "value": "tinted"}],
            "filename": "Resonance-Tinted.png",
            "idiom": "universal",
            "platform": "ios",
            "size": "1024x1024",
        },
    ],
    "info": {"author": "xcode", "version": 1},
}


def main():
    if not MASTER.exists():
        raise SystemExit(f"Missing master icon: {MASTER}")
    subprocess.run(["swift", "-", str(MASTER), str(TINTED)], input=SWIFT_SCRIPT, text=True, check=True)
    (APPICONSET / "Contents.json").write_text(json.dumps(CONTENTS, indent=2) + "\n", encoding="utf-8")
    print(f"Updated {APPICONSET} (Default/Dark: {MASTER.name}, Tinted: {TINTED.name})")


if __name__ == "__main__":
    main()
