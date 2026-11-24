import AppKit
import CoreGraphics
import Foundation

// Generates all 15 curated iOS 26 AppIcon sets (Light/Any, Dark, Tinted @ 1024x1024 Display-P3)
// plus crisp 240x240 @3x IconPreview imagesets inside Resonance/Assets.xcassets/
// from source masters in Scripts/IconSources/.

struct IconSpec {
    let index: Int
    let assetSetName: String
    let sourceFile: String
    let darkModeStyle: DarkStyle

    enum DarkStyle {
        case waveExtract(tintR: Double, tintG: Double, tintB: Double)
        case keepDeep
        case dimWarmStudio
    }
}

let specs: [IconSpec] = [
    .init(index: 1,  assetSetName: "AppIcon",               sourceFile: "01_sapphire_wave.jpg",   darkModeStyle: .waveExtract(tintR: 0.36, tintG: 0.58, tintB: 0.72)),
    .init(index: 2,  assetSetName: "AppIconSunset",         sourceFile: "02_sunset_wave.jpg",     darkModeStyle: .waveExtract(tintR: 0.78, tintG: 0.44, tintB: 0.34)),
    .init(index: 3,  assetSetName: "AppIconAurora",         sourceFile: "03_aurora_wave.jpg",     darkModeStyle: .waveExtract(tintR: 0.32, tintG: 0.72, tintB: 0.64)),
    .init(index: 4,  assetSetName: "AppIconObsidian",       sourceFile: "04_obsidian_wave.png",   darkModeStyle: .keepDeep),
    .init(index: 5,  assetSetName: "AppIconRoseQuartz",     sourceFile: "05_rose_quartz.jpg",     darkModeStyle: .dimWarmStudio),
    .init(index: 6,  assetSetName: "AppIconSwissMono",      sourceFile: "06_swiss_mono.jpg",      darkModeStyle: .keepDeep),
    .init(index: 7,  assetSetName: "AppIconLiquidRipple",   sourceFile: "07_liquid_ripple.jpg",   darkModeStyle: .dimWarmStudio),
    .init(index: 8,  assetSetName: "AppIconVioletOrb",      sourceFile: "08_violet_orb.jpg",      darkModeStyle: .keepDeep),
    .init(index: 9,  assetSetName: "AppIconAmberSun",       sourceFile: "09_amber_sun.jpg",       darkModeStyle: .dimWarmStudio),
    .init(index: 10, assetSetName: "AppIconCopperCoil",     sourceFile: "10_copper_coil.jpg",     darkModeStyle: .keepDeep),
    .init(index: 11, assetSetName: "AppIconPrismSpectrum",  sourceFile: "11_prism_spectrum.jpg",  darkModeStyle: .dimWarmStudio),
    .init(index: 12, assetSetName: "AppIconEmeraldPulse",   sourceFile: "12_emerald_pulse.jpg",   darkModeStyle: .keepDeep),
    .init(index: 13, assetSetName: "AppIconVinyl",          sourceFile: "13_vinyl_craft.jpg",     darkModeStyle: .dimWarmStudio),
    .init(index: 14, assetSetName: "AppIconCrystalFork",    sourceFile: "14_crystal_fork.jpg",    darkModeStyle: .keepDeep),
    .init(index: 15, assetSetName: "AppIconTitaniumDial",   sourceFile: "15_titanium_dial.jpg",   darkModeStyle: .keepDeep),
]

let fm = FileManager.default
let root = URL(fileURLWithPath: fm.currentDirectoryPath)
let srcDir = root.appendingPathComponent("Scripts/IconSources")
let assetsDir = root.appendingPathComponent("Resonance/Assets.xcassets")
let buildDir = root.appendingPathComponent(".build/icon-fresh")
try? fm.createDirectory(at: buildDir, withIntermediateDirectories: true)

let size = 1024
let previewSize = 240
let cs = CGColorSpace(name: CGColorSpace.displayP3) ?? CGColorSpaceCreateDeviceRGB()

func makeOpaqueCtx(_ w: Int, _ h: Int) -> CGContext {
    let ctx = CGContext(
        data: nil, width: w, height: h,
        bitsPerComponent: 8, bytesPerRow: w * 4,
        space: cs,
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    )!
    ctx.interpolationQuality = .high
    return ctx
}

@inline(__always) func clamp01(_ v: Double) -> Double { max(0.0, min(1.0, v)) }

func savePNG(_ img: CGImage, _ url: URL) {
    let rep = NSBitmapImageRep(cgImage: img)
    try! rep.representation(using: .png, properties: [:])!.write(to: url)
}

func renderVariants(from srcCG: CGImage, style: IconSpec.DarkStyle) -> (light: CGImage, dark: CGImage, tinted: CGImage, preview: CGImage) {
    let lightCtx = makeOpaqueCtx(size, size)
    lightCtx.draw(srcCG, in: CGRect(x: 0, y: 0, width: size, height: size))
    let lightImg = lightCtx.makeImage()!

    let prevCtx = makeOpaqueCtx(previewSize, previewSize)
    prevCtx.draw(lightImg, in: CGRect(x: 0, y: 0, width: previewSize, height: previewSize))
    let previewImg = prevCtx.makeImage()!

    let srcBuf = lightCtx.data!.assumingMemoryBound(to: UInt8.self)
    let darkCtx = makeOpaqueCtx(size, size)
    let darkBuf = darkCtx.data!.assumingMemoryBound(to: UInt8.self)
    let tintCtx = makeOpaqueCtx(size, size)
    let tintBuf = tintCtx.data!.assumingMemoryBound(to: UInt8.self)

    // Estimate corner background brightness to decide tinted contrast polarity
    var cornerSum = 0.0
    for (cx, cy) in [(16, 16), (size - 17, 16), (16, size - 17), (size - 17, size - 17)] {
        let i = (cy * size + cx) * 4
        let l = 0.2126 * Double(srcBuf[i]) + 0.7152 * Double(srcBuf[i + 1]) + 0.0722 * Double(srcBuf[i + 2])
        cornerSum += l / 255.0
    }
    let avgCornerLum = cornerSum / 4.0

    for y in 0..<size {
        let ny = Double(y) / Double(size - 1)
        let leftIdx = (y * size + 10) * 4
        let rightIdx = (y * size + (size - 11)) * 4
        let bgR = (Double(srcBuf[leftIdx]) + Double(srcBuf[rightIdx])) / 510.0
        let bgG = (Double(srcBuf[leftIdx + 1]) + Double(srcBuf[rightIdx + 1])) / 510.0
        let bgB = (Double(srcBuf[leftIdx + 2]) + Double(srcBuf[rightIdx + 2])) / 510.0

        let darkBgR = 0.095 * (1.0 - ny) + 0.036 * ny
        let darkBgG = 0.114 * (1.0 - ny) + 0.046 * ny
        let darkBgB = 0.162 * (1.0 - ny) + 0.074 * ny
        let tintBg = 0.135 * (1.0 - ny) + 0.048 * ny

        for x in 0..<size {
            let idx = (y * size + x) * 4
            let r = Double(srcBuf[idx]) / 255.0
            let g = Double(srcBuf[idx + 1]) / 255.0
            let b = Double(srcBuf[idx + 2]) / 255.0
            let lum = 0.2126 * r + 0.7152 * g + 0.0722 * b

            // Distance from scanline edge backdrop (captures subject vs backdrop cleanly)
            let dR = max(0.0, r - bgR)
            let dG = max(0.0, g - bgG)
            let dB = max(0.0, b - bgB)
            let colorDist = sqrt(pow(r - bgR, 2) + pow(g - bgG, 2) + pow(b - bgB, 2))

            // 1. Dark Mode Variant
            var outDR = r, outDG = g, outDB = b
            switch style {
            case let .waveExtract(tR, tG, tB):
                // Find the strongest positive lift channel above the vivid gradient backdrop
                let minBg = min(bgR, min(bgG, bgB))
                let head = max(0.22, 1.0 - minBg)
                let lift: Double = {
                    if bgB >= bgR && bgB >= bgG { return clamp01(dR / max(0.25, 1.0 - bgR)) }
                    if bgR >= bgG && bgR >= bgB { return clamp01((dG * 0.65 + dB * 0.35) / head) }
                    return clamp01((dR * 0.75 + dB * 0.25) / head)
                }()
                let halo = clamp01((dR + dG + dB) * 0.62)
                let body = pow(lift, 1.15)
                let spec = pow(clamp01((lift - 0.50) / 0.50), 1.55)
                outDR = clamp01(darkBgR + (tR * 0.28) * halo + tR * body + 0.52 * spec)
                outDG = clamp01(darkBgG + (tG * 0.35) * halo + tG * body + 0.42 * spec)
                outDB = clamp01(darkBgB + (tB * 0.48) * halo + tB * body + 0.32 * spec)
            case .keepDeep:
                // Already refined dark artwork — subtle studio contrast polish
                outDR = clamp01(pow(r, 1.06))
                outDG = clamp01(pow(g, 1.06))
                outDB = clamp01(pow(b, 1.06))
            case .dimWarmStudio:
                // Calm night-dimming for light porcelain icons (gentle matte darkening so they sit softly on Dark Home Screens)
                outDR = clamp01(pow(r, 1.24) * 0.86)
                outDG = clamp01(pow(g, 1.24) * 0.87)
                outDB = clamp01(pow(b, 1.22) * 0.90)
            }

            darkBuf[idx]     = UInt8(round(outDR * 255.0))
            darkBuf[idx + 1] = UInt8(round(outDG * 255.0))
            darkBuf[idx + 2] = UInt8(round(outDB * 255.0))
            darkBuf[idx + 3] = 255

            // 2. Tinted Variant (pure iOS 26 monochrome grayscale, bright subject on dark neutral backdrop)
            let tLum: Double
            switch style {
            case .waveExtract:
                let minBg = min(bgR, min(bgG, bgB))
                let head = max(0.22, 1.0 - minBg)
                let lift: Double = {
                    if bgB >= bgR && bgB >= bgG { return clamp01(dR / max(0.25, 1.0 - bgR)) }
                    if bgR >= bgG && bgR >= bgB { return clamp01((dG * 0.65 + dB * 0.35) / head) }
                    return clamp01((dR * 0.75 + dB * 0.25) / head)
                }()
                let halo = clamp01((dR + dG + dB) * 0.55)
                let body = pow(lift, 1.15)
                let spec = pow(clamp01((lift - 0.50) / 0.50), 1.55)
                tLum = clamp01(tintBg + 0.14 * halo + 0.58 * body + 0.36 * spec)
            case .keepDeep:
                tLum = clamp01(tintBg * 0.45 + pow(lum, 0.92) * 0.92)
            case .dimWarmStudio:
                if avgCornerLum > 0.62 {
                    // Light-background object: lift subject contrast cleanly against dark charcoal for Tinted mode
                    let subject = clamp01(colorDist * 2.1)
                    tLum = clamp01(tintBg + subject * 0.72 + (1.0 - lum) * 0.32)
                } else {
                    tLum = clamp01(tintBg * 0.5 + lum * 0.85)
                }
            }
            let tb = UInt8(round(tLum * 255.0))
            tintBuf[idx]     = tb
            tintBuf[idx + 1] = tb
            tintBuf[idx + 2] = tb
            tintBuf[idx + 3] = 255
        }
    }

    return (lightImg, darkCtx.makeImage()!, tintCtx.makeImage()!, previewImg)
}

func writeAppIconSet(name: String, light: CGImage, dark: CGImage, tinted: CGImage) {
    let dir = assetsDir.appendingPathComponent("\(name).appiconset")
    try! fm.createDirectory(at: dir, withIntermediateDirectories: true)
    let fLight = "\(name).png"
    let fDark = "\(name)-Dark.png"
    let fTint = "\(name)-Tinted.png"
    // Clean any legacy filenames inside folder
    if let items = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) {
        for u in items where u.pathExtension == "png" {
            try? fm.removeItem(at: u)
        }
    }
    savePNG(light, dir.appendingPathComponent(fLight))
    savePNG(dark, dir.appendingPathComponent(fDark))
    savePNG(tinted, dir.appendingPathComponent(fTint))

    let json = """
    {
      "images" : [
        {
          "filename" : "\(fLight)",
          "idiom" : "universal",
          "platform" : "ios",
          "size" : "1024x1024"
        },
        {
          "appearances" : [
            {
              "appearance" : "luminosity",
              "value" : "dark"
            }
          ],
          "filename" : "\(fDark)",
          "idiom" : "universal",
          "platform" : "ios",
          "size" : "1024x1024"
        },
        {
          "appearances" : [
            {
              "appearance" : "luminosity",
              "value" : "tinted"
            }
          ],
          "filename" : "\(fTint)",
          "idiom" : "universal",
          "platform" : "ios",
          "size" : "1024x1024"
        }
      ],
      "info" : {
        "author" : "xcode",
        "version" : 1
      }
    }
    """
    try! json.write(to: dir.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
}

func writePreviewImageSet(index: Int, preview: CGImage) {
    let setName = String(format: "IconPreview_%02d", index)
    let dir = assetsDir.appendingPathComponent("\(setName).imageset")
    try! fm.createDirectory(at: dir, withIntermediateDirectories: true)
    let fname = "\(setName)@3x.png"
    savePNG(preview, dir.appendingPathComponent(fname))
    let json = """
    {
      "images" : [
        {
          "filename" : "\(fname)",
          "idiom" : "universal",
          "scale" : "3x"
        }
      ],
      "info" : {
        "author" : "xcode",
        "version" : 1
      }
    }
    """
    try! json.write(to: dir.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
}

var lightGrid: [CGImage] = []

for spec in specs {
    let fileURL = srcDir.appendingPathComponent(spec.sourceFile)
    guard let nsImg = NSImage(contentsOf: fileURL) else {
        fatalError("Missing icon source: \(fileURL.path)")
    }
    var rect = CGRect(origin: .zero, size: nsImg.size)
    let srcCG = nsImg.cgImage(forProposedRect: &rect, context: nil, hints: nil)!

    let variants = renderVariants(from: srcCG, style: spec.darkModeStyle)
    writeAppIconSet(name: spec.assetSetName, light: variants.light, dark: variants.dark, tinted: variants.tinted)
    writePreviewImageSet(index: spec.index, preview: variants.preview)
    lightGrid.append(variants.light)
    print(String(format: "Built %02d %-22s (Light/Dark/Tinted + Preview)", spec.index, (spec.assetSetName as NSString).utf8String!))
}

// Render 5x3 overview sheet of all 15 icons in iOS squircle frames
let cols = 5, rows = 3
let tile: CGFloat = 180, gap: CGFloat = 34, pad: CGFloat = 52
let cw = Int(pad * 2 + CGFloat(cols) * tile + CGFloat(cols - 1) * gap)
let ch = Int(pad * 2 + CGFloat(rows) * tile + CGFloat(rows - 1) * gap)
let gCtx = CGContext(data: nil, width: cw, height: ch, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
gCtx.interpolationQuality = .high
gCtx.setFillColor(CGColor(colorSpace: cs, components: [0.94, 0.95, 0.97, 1])!)
gCtx.fill(CGRect(x: 0, y: 0, width: cw, height: ch))

for (i, img) in lightGrid.enumerated() {
    let r = i / cols
    let c = i % cols
    let x = pad + CGFloat(c) * (tile + gap)
    let y = CGFloat(ch) - pad - tile - CGFloat(r) * (tile + gap)
    let rect = CGRect(x: x, y: y, width: tile, height: tile)
    let path = CGPath(roundedRect: rect, cornerWidth: tile * 0.225, cornerHeight: tile * 0.225, transform: nil)
    gCtx.saveGState()
    gCtx.setShadow(offset: CGSize(width: 0, height: -8), blur: 20, color: CGColor(colorSpace: cs, components: [0, 0, 0, 0.20])!)
    gCtx.addPath(path)
    gCtx.setFillColor(CGColor(colorSpace: cs, components: [0, 0, 0, 1])!)
    gCtx.fillPath()
    gCtx.restoreGState()
    gCtx.saveGState()
    gCtx.addPath(path)
    gCtx.clip()
    gCtx.draw(img, in: rect)
    gCtx.restoreGState()
}
savePNG(gCtx.makeImage()!, buildDir.appendingPathComponent("all_15_icons_preview.png"))
print("ALL 15 APP ICON SETS GENERATED SUCCESSFULLY!")
