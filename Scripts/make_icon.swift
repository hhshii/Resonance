import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Generates size-optimized PNG app icons (strictly PNG for App Store ITMS-90033)
// and 240px HEIC in-app previews:
// - Primary AppIcon: Single Size 1024px sRGB PNG (crisp Light + 256->1024 block-compressed Dark/Tinted)
// - 14 Alternate Icons: All Sizes concrete sRGB PNGs (up to 180px iPhone / 167px iPad, packed into ~1.2 MB atlas)

struct IconSpec {
    enum DarkStyle { case waveExtract(tintR: Double, tintG: Double, tintB: Double), keepDeep, dimWarmStudio }
    let index: Int
    let assetSetName: String
    let sourceFile: String
    let darkModeStyle: DarkStyle
}

let specs: [IconSpec] = [
    .init(index: 1,  assetSetName: "AppIcon",              sourceFile: "01_sapphire_wave.jpg",  darkModeStyle: .waveExtract(tintR: 0.36, tintG: 0.58, tintB: 0.72)),
    .init(index: 2,  assetSetName: "AppIconSunset",        sourceFile: "02_sunset_wave.jpg",    darkModeStyle: .waveExtract(tintR: 0.78, tintG: 0.44, tintB: 0.34)),
    .init(index: 3,  assetSetName: "AppIconAurora",        sourceFile: "03_aurora_wave.jpg",    darkModeStyle: .waveExtract(tintR: 0.32, tintG: 0.72, tintB: 0.64)),
    .init(index: 4,  assetSetName: "AppIconObsidian",      sourceFile: "04_obsidian_wave.png",  darkModeStyle: .keepDeep),
    .init(index: 5,  assetSetName: "AppIconRoseQuartz",    sourceFile: "05_rose_quartz.jpg",    darkModeStyle: .dimWarmStudio),
    .init(index: 6,  assetSetName: "AppIconSwissMono",     sourceFile: "06_swiss_mono.jpg",     darkModeStyle: .keepDeep),
    .init(index: 7,  assetSetName: "AppIconLiquidRipple",  sourceFile: "07_liquid_ripple.jpg",  darkModeStyle: .dimWarmStudio),
    .init(index: 8,  assetSetName: "AppIconVioletOrb",     sourceFile: "08_violet_orb.jpg",     darkModeStyle: .keepDeep),
    .init(index: 9,  assetSetName: "AppIconAmberSun",      sourceFile: "09_amber_sun.jpg",      darkModeStyle: .dimWarmStudio),
    .init(index: 10, assetSetName: "AppIconCopperCoil",    sourceFile: "10_copper_coil.jpg",    darkModeStyle: .keepDeep),
    .init(index: 11, assetSetName: "AppIconPrismSpectrum", sourceFile: "11_prism_spectrum.jpg", darkModeStyle: .dimWarmStudio),
    .init(index: 12, assetSetName: "AppIconEmeraldPulse",  sourceFile: "12_emerald_pulse.jpg",  darkModeStyle: .keepDeep),
    .init(index: 13, assetSetName: "AppIconVinyl",         sourceFile: "13_vinyl_craft.jpg",    darkModeStyle: .dimWarmStudio),
    .init(index: 14, assetSetName: "AppIconCrystalFork",   sourceFile: "14_crystal_fork.jpg",   darkModeStyle: .keepDeep),
    .init(index: 15, assetSetName: "AppIconTitaniumDial",  sourceFile: "15_titanium_dial.jpg",  darkModeStyle: .keepDeep),
]

let fm = FileManager.default
let root = URL(fileURLWithPath: fm.currentDirectoryPath)
let srcDir = root.appendingPathComponent("Scripts/IconSources")
let assetsDir = root.appendingPathComponent("Resonance/Assets.xcassets")
let buildDir = root.appendingPathComponent(".build/icon-fresh")
try? fm.createDirectory(at: buildDir, withIntermediateDirectories: true)

let size = 1024, homeBlockSize = 256, previewSize = 240
let cs = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
let grayCS = CGColorSpace(name: CGColorSpace.genericGrayGamma2_2) ?? CGColorSpaceCreateDeviceGray()
let previewCS = CGColorSpace(name: CGColorSpace.displayP3) ?? cs

func makeCtx(_ w: Int, _ h: Int, grayscale: Bool = false, colorSpace: CGColorSpace = cs) -> CGContext {
    let ctx = CGContext(
        data: nil, width: w, height: h, bitsPerComponent: 8,
        bytesPerRow: grayscale ? w : w * 4,
        space: grayscale ? grayCS : colorSpace,
        bitmapInfo: (grayscale ? CGImageAlphaInfo.none : .noneSkipLast).rawValue
    )!
    ctx.interpolationQuality = .high
    return ctx
}

func resizeOpaque(_ img: CGImage, to px: Int) -> CGImage {
    let ctx = makeCtx(px, px)
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: px, height: px))
    return ctx.makeImage()!
}

// Downscale to `blockPx` (still sharper than 180px @3x Home Screen) then exact integer
// nearest-neighbor upscale to 1024px so actool's deflate/LZFSE achieves ~8-10x compression.
func blockCompress1024(_ img: CGImage, blockPx: Int, grayscale: Bool) -> CGImage {
    let small = makeCtx(blockPx, blockPx, grayscale: grayscale)
    small.draw(img, in: CGRect(x: 0, y: 0, width: blockPx, height: blockPx))
    let big = makeCtx(size, size, grayscale: grayscale)
    big.interpolationQuality = .none
    big.draw(small.makeImage()!, in: CGRect(x: 0, y: 0, width: size, height: size))
    return big.makeImage()!
}

@inline(__always) func clamp01(_ v: Double) -> Double { max(0.0, min(1.0, v)) }

@inline(__always) func waveLift(bgR: Double, bgG: Double, bgB: Double, dR: Double, dG: Double, dB: Double) -> Double {
    let head = max(0.22, 1.0 - min(bgR, min(bgG, bgB)))
    if bgB >= bgR && bgB >= bgG { return clamp01(dR / max(0.25, 1.0 - bgR)) }
    if bgR >= bgG && bgR >= bgB { return clamp01((dG * 0.65 + dB * 0.35) / head) }
    return clamp01((dR * 0.75 + dB * 0.25) / head)
}

func savePNG(_ img: CGImage, _ url: URL) {
    try! NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])!.write(to: url, options: .atomic)
}

func encodeImage(_ image: CGImage, type: UTType, options: [CFString: Any], for url: URL) throws -> Data {
    let data = NSMutableData()
    guard let destination = CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil) else {
        throw CocoaError(.fileWriteUnknown, userInfo: [NSURLErrorKey: url])
    }
    CGImageDestinationAddImage(destination, image, options as CFDictionary)
    guard CGImageDestinationFinalize(destination) else {
        throw CocoaError(.fileWriteUnknown, userInfo: [NSURLErrorKey: url])
    }
    return data as Data
}

func renderVariants(from srcCG: CGImage, style: IconSpec.DarkStyle) -> (light: CGImage, dark: CGImage, tinted: CGImage, preview: CGImage) {
    let lightCtx = makeCtx(size, size)
    lightCtx.draw(srcCG, in: CGRect(x: 0, y: 0, width: size, height: size))
    let lightImg = lightCtx.makeImage()!

    let prevCtx = makeCtx(previewSize, previewSize, colorSpace: previewCS)
    prevCtx.draw(srcCG, in: CGRect(x: 0, y: 0, width: previewSize, height: previewSize))
    let previewImg = prevCtx.makeImage()!

    let srcBuf = lightCtx.data!.assumingMemoryBound(to: UInt8.self)
    let darkCtx = makeCtx(size, size), darkBuf = darkCtx.data!.assumingMemoryBound(to: UInt8.self)
    let tintCtx = makeCtx(size, size), tintBuf = tintCtx.data!.assumingMemoryBound(to: UInt8.self)

    // Estimate corner background brightness to decide tinted contrast polarity
    let avgCornerLum = [(16, 16), (size - 17, 16), (16, size - 17), (size - 17, size - 17)].reduce(0.0) { acc, pt in
        let i = (pt.1 * size + pt.0) * 4
        return acc + (0.2126 * Double(srcBuf[i]) + 0.7152 * Double(srcBuf[i + 1]) + 0.0722 * Double(srcBuf[i + 2])) / 255.0
    } / 4.0

    for y in 0..<size {
        let ny = Double(y) / Double(size - 1)
        let leftIdx = (y * size + 10) * 4, rightIdx = (y * size + (size - 11)) * 4
        let bgR = (Double(srcBuf[leftIdx]) + Double(srcBuf[rightIdx])) / 510.0
        let bgG = (Double(srcBuf[leftIdx + 1]) + Double(srcBuf[rightIdx + 1])) / 510.0
        let bgB = (Double(srcBuf[leftIdx + 2]) + Double(srcBuf[rightIdx + 2])) / 510.0

        let darkBgR = 0.095 * (1.0 - ny) + 0.036 * ny
        let darkBgG = 0.114 * (1.0 - ny) + 0.046 * ny
        let darkBgB = 0.162 * (1.0 - ny) + 0.074 * ny
        let tintBg = 0.135 * (1.0 - ny) + 0.048 * ny

        for x in 0..<size {
            let idx = (y * size + x) * 4
            let r = Double(srcBuf[idx]) / 255.0, g = Double(srcBuf[idx + 1]) / 255.0, b = Double(srcBuf[idx + 2]) / 255.0
            let lum = 0.2126 * r + 0.7152 * g + 0.0722 * b
            let dR = max(0.0, r - bgR), dG = max(0.0, g - bgG), dB = max(0.0, b - bgB)
            let colorDist = sqrt(pow(r - bgR, 2) + pow(g - bgG, 2) + pow(b - bgB, 2))

            let outDR: Double, outDG: Double, outDB: Double, tLum: Double
            switch style {
            case let .waveExtract(tR, tG, tB):
                let lift = waveLift(bgR: bgR, bgG: bgG, bgB: bgB, dR: dR, dG: dG, dB: dB)
                let body = pow(lift, 1.15), spec = pow(clamp01((lift - 0.50) / 0.50), 1.55)
                let dSum = dR + dG + dB
                let haloD = clamp01(dSum * 0.62), haloT = clamp01(dSum * 0.55)
                outDR = clamp01(darkBgR + (tR * 0.28) * haloD + tR * body + 0.52 * spec)
                outDG = clamp01(darkBgG + (tG * 0.35) * haloD + tG * body + 0.42 * spec)
                outDB = clamp01(darkBgB + (tB * 0.48) * haloD + tB * body + 0.32 * spec)
                tLum = clamp01(tintBg + 0.14 * haloT + 0.58 * body + 0.36 * spec)
            case .keepDeep:
                outDR = clamp01(pow(r, 1.06))
                outDG = clamp01(pow(g, 1.06))
                outDB = clamp01(pow(b, 1.06))
                tLum = clamp01(tintBg * 0.45 + pow(lum, 0.92) * 0.92)
            case .dimWarmStudio:
                outDR = clamp01(pow(r, 1.24) * 0.86)
                outDG = clamp01(pow(g, 1.24) * 0.87)
                outDB = clamp01(pow(b, 1.22) * 0.90)
                tLum = avgCornerLum > 0.62
                    ? clamp01(tintBg + clamp01(colorDist * 2.1) * 0.72 + (1.0 - lum) * 0.32)
                    : clamp01(tintBg * 0.5 + lum * 0.85)
            }

            darkBuf[idx] = UInt8(round(outDR * 255.0))
            darkBuf[idx + 1] = UInt8(round(outDG * 255.0))
            darkBuf[idx + 2] = UInt8(round(outDB * 255.0))
            darkBuf[idx + 3] = 255

            let tb = UInt8(round(tLum * 255.0))
            tintBuf[idx] = tb
            tintBuf[idx + 1] = tb
            tintBuf[idx + 2] = tb
            tintBuf[idx + 3] = 255
        }
    }
    return (lightImg, darkCtx.makeImage()!, tintCtx.makeImage()!, previewImg)
}

func writeContents(_ images: [[String: Any]], in directory: URL, keepingFiles keepFiles: Set<String>) throws {
    let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
    let json = try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
    try json.write(to: directory.appendingPathComponent("Contents.json"), options: .atomic)
    for url in (try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        where url.lastPathComponent != "Contents.json" && !keepFiles.contains(url.lastPathComponent) {
        try fm.removeItem(at: url)
    }
}

func writePrimaryAppIconSet(name: String, light: CGImage, dark: CGImage, tinted: CGImage) throws {
    let dir = assetsDir.appendingPathComponent("\(name).appiconset")
    try fm.createDirectory(at: dir, withIntermediateDirectories: true)
    let variants: [(String, CGImage, String?)] = [
        ("", light, nil),
        ("-Dark", blockCompress1024(dark, blockPx: homeBlockSize, grayscale: false), "dark"),
        ("-Tinted", blockCompress1024(tinted, blockPx: homeBlockSize, grayscale: true), "tinted"),
    ]
    var keepFiles: Set<String> = []
    let images = variants.map { suffix, image, appearance -> [String: Any] in
        let file = "\(name)\(suffix).png"
        keepFiles.insert(file)
        savePNG(image, dir.appendingPathComponent(file))
        var entry: [String: Any] = ["filename": file, "idiom": "universal", "platform": "ios", "size": "\(size)x\(size)"]
        if let appearance { entry["appearances"] = [["appearance": "luminosity", "value": appearance]] }
        return entry
    }
    try writeContents(images, in: dir, keepingFiles: keepFiles)
}

func writeAlternateAppIconSet(name: String, light: CGImage) throws {
    let dir = assetsDir.appendingPathComponent("\(name).appiconset")
    try fm.createDirectory(at: dir, withIntermediateDirectories: true)

    // Concrete iPhone & iPad sizes packed into ~1.2 MB thinned texture atlas (no 1024px marketing slot needed).
    let slots: [(String, String, String, Int)] = [
        ("iphone", "20x20", "2x", 40), ("iphone", "20x20", "3x", 60), ("iphone", "29x29", "2x", 58), ("iphone", "29x29", "3x", 87),
        ("iphone", "40x40", "2x", 80), ("iphone", "40x40", "3x", 120), ("iphone", "60x60", "2x", 120), ("iphone", "60x60", "3x", 180),
        ("ipad", "20x20", "1x", 20), ("ipad", "20x20", "2x", 40), ("ipad", "29x29", "1x", 29), ("ipad", "29x29", "2x", 58),
        ("ipad", "40x40", "1x", 40), ("ipad", "40x40", "2x", 80), ("ipad", "76x76", "1x", 76), ("ipad", "76x76", "2x", 152),
        ("ipad", "83.5x83.5", "2x", 167),
    ]
    var keepFiles: Set<String> = []
    let images: [[String: Any]] = slots.map { idiom, slotSize, scale, px in
        let file = "\(name)-\(px).png"
        if keepFiles.insert(file).inserted { savePNG(resizeOpaque(light, to: px), dir.appendingPathComponent(file)) }
        return ["filename": file, "idiom": idiom, "scale": scale, "size": slotSize]
    }
    try writeContents(images, in: dir, keepingFiles: keepFiles)
}

func writePreviewImageSet(index: Int, preview: CGImage) throws {
    let setName = String(format: "IconPreview_%02d", index)
    let dir = assetsDir.appendingPathComponent("\(setName).imageset")
    try fm.createDirectory(at: dir, withIntermediateDirectories: true)
    let filename = "\(setName)@3x.heic", url = dir.appendingPathComponent(filename)
    try encodeImage(preview, type: .heic, options: [kCGImageDestinationLossyCompressionQuality: 0.85], for: url).write(to: url, options: .atomic)
    try writeContents([["filename": filename, "idiom": "universal", "scale": "3x"]], in: dir, keepingFiles: [filename])
}

var lightGrid: [CGImage] = []
for spec in specs {
    let fileURL = srcDir.appendingPathComponent(spec.sourceFile)
    guard let nsImg = NSImage(contentsOf: fileURL) else { fatalError("Missing icon source: \(fileURL.path)") }
    var rect = CGRect(origin: .zero, size: nsImg.size)
    let variants = renderVariants(from: nsImg.cgImage(forProposedRect: &rect, context: nil, hints: nil)!, style: spec.darkModeStyle)
    if spec.assetSetName == "AppIcon" {
        try writePrimaryAppIconSet(name: spec.assetSetName, light: variants.light, dark: variants.dark, tinted: variants.tinted)
        print(String(format: "Built %02d %-22s (Primary 1024 Light + compact Dark/Tinted + Preview)", spec.index, (spec.assetSetName as NSString).utf8String!))
    } else {
        try writeAlternateAppIconSet(name: spec.assetSetName, light: variants.light)
        print(String(format: "Built %02d %-22s (Alternate All-Sizes PNG + Preview)", spec.index, (spec.assetSetName as NSString).utf8String!))
    }
    try writePreviewImageSet(index: spec.index, preview: variants.preview)
    lightGrid.append(variants.light)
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
    let rect = CGRect(x: pad + CGFloat(i % cols) * (tile + gap), y: CGFloat(ch) - pad - tile - CGFloat(i / cols) * (tile + gap), width: tile, height: tile)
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
