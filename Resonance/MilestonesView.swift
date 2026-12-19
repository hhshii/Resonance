import Metal
import QuartzCore
import SceneKit
import SwiftUI
import UIKit

// MARK: - PBR Metallic Spec & Studio Environment

private struct MedalPBRMaterialSpec {
    let bodyColor, rimAccent, enamelMid, enamelTop, enamelBottom: UIColor
    let motifBright, motifMid, motifAccent, motifDeep, textTop, textBottom: UIColor
    let metalness, roughness, clearCoat: CGFloat
    let glowHex: Color

    private static func u(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> UIColor {
        UIColor(red: r, green: g, blue: b, alpha: 1)
    }

    static func resolve(_ metal: MilestoneMetal, unlocked: Bool) -> MedalPBRMaterialSpec {
        guard unlocked else { return locked }
        switch metal {
        case .gold:
            return .init(bodyColor: u(0.92, 0.72, 0.28), rimAccent: u(1.00, 0.94, 0.72), enamelMid: u(0.58, 0.36, 0.08),
                         enamelTop: u(0.29, 0.17, 0.04), enamelBottom: u(0.11, 0.06, 0.01), motifBright: u(1.00, 0.91, 0.58),
                         motifMid: u(0.86, 0.55, 0.11), motifAccent: u(0.99, 0.76, 0.18), motifDeep: u(0.45, 0.27, 0.05),
                         textTop: u(1.00, 0.98, 0.90), textBottom: u(0.95, 0.78, 0.36), metalness: 0.94, roughness: 0.19,
                         clearCoat: 0.35, glowHex: Color(red: 1.0, green: 0.80, blue: 0.32))
        case .sapphire:
            return .init(bodyColor: u(0.32, 0.58, 0.94), rimAccent: u(0.80, 0.91, 1.00), enamelMid: u(0.18, 0.42, 0.84),
                         enamelTop: u(0.08, 0.16, 0.32), enamelBottom: u(0.03, 0.07, 0.16), motifBright: u(0.56, 0.82, 1.00),
                         motifMid: u(0.18, 0.43, 0.86), motifAccent: u(0.24, 0.74, 0.98), motifDeep: u(0.12, 0.25, 0.48),
                         textTop: u(1.00, 1.00, 1.00), textBottom: u(0.56, 0.82, 1.00), metalness: 0.90, roughness: 0.20,
                         clearCoat: 0.40, glowHex: Color(red: 0.32, green: 0.68, blue: 1.0))
        case .emerald:
            return .init(bodyColor: u(0.22, 0.76, 0.58), rimAccent: u(0.74, 0.98, 0.88), enamelMid: u(0.08, 0.60, 0.44),
                         enamelTop: u(0.04, 0.23, 0.17), enamelBottom: u(0.02, 0.11, 0.08), motifBright: u(0.54, 0.97, 0.79),
                         motifMid: u(0.09, 0.62, 0.45), motifAccent: u(0.20, 0.84, 0.62), motifDeep: u(0.07, 0.34, 0.25),
                         textTop: u(0.95, 1.00, 0.98), textBottom: u(0.45, 0.93, 0.76), metalness: 0.90, roughness: 0.20,
                         clearCoat: 0.38, glowHex: Color(red: 0.22, green: 0.86, blue: 0.66))
        case .copper:
            return .init(bodyColor: u(0.88, 0.50, 0.32), rimAccent: u(1.00, 0.82, 0.70), enamelMid: u(0.64, 0.28, 0.14),
                         enamelTop: u(0.28, 0.11, 0.05), enamelBottom: u(0.11, 0.04, 0.02), motifBright: u(1.00, 0.78, 0.62),
                         motifMid: u(0.85, 0.42, 0.22), motifAccent: u(0.98, 0.58, 0.32), motifDeep: u(0.42, 0.18, 0.09),
                         textTop: u(1.00, 0.95, 0.90), textBottom: u(0.95, 0.66, 0.48), metalness: 0.93, roughness: 0.20,
                         clearCoat: 0.34, glowHex: Color(red: 0.96, green: 0.56, blue: 0.36))
        case .amethyst:
            return .init(bodyColor: u(0.62, 0.48, 0.95), rimAccent: u(0.88, 0.81, 1.00), enamelMid: u(0.50, 0.30, 0.88),
                         enamelTop: u(0.17, 0.09, 0.32), enamelBottom: u(0.07, 0.03, 0.15), motifBright: u(0.87, 0.78, 1.00),
                         motifMid: u(0.52, 0.30, 0.90), motifAccent: u(0.75, 0.52, 0.99), motifDeep: u(0.26, 0.14, 0.49),
                         textTop: u(0.98, 0.96, 1.00), textBottom: u(0.79, 0.68, 1.00), metalness: 0.90, roughness: 0.20,
                         clearCoat: 0.40, glowHex: Color(red: 0.70, green: 0.55, blue: 1.0))
        case .titanium:
            return .init(bodyColor: u(0.76, 0.80, 0.87), rimAccent: u(0.96, 0.98, 1.00), enamelMid: u(0.36, 0.39, 0.46),
                         enamelTop: u(0.17, 0.19, 0.24), enamelBottom: u(0.07, 0.08, 0.11), motifBright: u(0.96, 0.97, 0.99),
                         motifMid: u(0.58, 0.62, 0.70), motifAccent: u(0.98, 0.57, 0.24), motifDeep: u(0.28, 0.31, 0.38),
                         textTop: u(1.00, 1.00, 1.00), textBottom: u(0.78, 0.82, 0.90), metalness: 0.94, roughness: 0.21,
                         clearCoat: 0.34, glowHex: Color(red: 0.84, green: 0.88, blue: 0.95))
        }
    }

    static let locked = MedalPBRMaterialSpec(
        bodyColor: u(0.26, 0.28, 0.33), rimAccent: u(0.50, 0.53, 0.60), enamelMid: u(0.19, 0.21, 0.25),
        enamelTop: u(0.13, 0.14, 0.18), enamelBottom: u(0.07, 0.08, 0.10), motifBright: u(0.52, 0.55, 0.62),
        motifMid: u(0.34, 0.37, 0.43), motifAccent: u(0.46, 0.50, 0.58), motifDeep: u(0.17, 0.19, 0.23),
        textTop: u(0.66, 0.69, 0.75), textBottom: u(0.42, 0.45, 0.52), metalness: 0.78, roughness: 0.46,
        clearCoat: 0.10, glowHex: Color(red: 0.45, green: 0.48, blue: 0.56)
    )

    static func progressUIColor(for metal: MilestoneMetal) -> UIColor { resolve(metal, unlocked: true).rimAccent }
}

private enum MedalStudioTextures {
    static let environmentMap: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 512, height: 256)).image { ctx in
        let cg = ctx.cgContext
        let baseColors = [
            UIColor(red: 0.14, green: 0.16, blue: 0.22, alpha: 1).cgColor,
            UIColor(red: 0.04, green: 0.05, blue: 0.07, alpha: 1).cgColor,
            UIColor(red: 0.08, green: 0.09, blue: 0.12, alpha: 1).cgColor,
            UIColor(red: 0.02, green: 0.02, blue: 0.03, alpha: 1).cgColor,
        ]
        if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: baseColors as CFArray, locations: [0, 0.42, 0.62, 1]) {
            cg.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: 256), options: [])
        }
        let boxes: [(CGRect, UIColor, CGFloat)] = [
            (CGRect(x: 40, y: 12, width: 220, height: 48), UIColor(white: 1, alpha: 0.74), 18),
            (CGRect(x: 310, y: 24, width: 150, height: 40), UIColor(red: 0.88, green: 0.94, blue: 1, alpha: 0.68), 16),
            (CGRect(x: 112, y: 78, width: 24, height: 112), UIColor(white: 1, alpha: 0.72), 10),
            (CGRect(x: 382, y: 84, width: 28, height: 108), UIColor(red: 1, green: 0.95, blue: 0.88, alpha: 0.65), 12),
            (CGRect(x: 160, y: 196, width: 200, height: 34), UIColor(red: 0.72, green: 0.78, blue: 0.88, alpha: 0.30), 16),
        ]
        for (rect, color, blur) in boxes {
            cg.saveGState()
            cg.setShadow(offset: .zero, blur: blur, color: color.cgColor)
            cg.setFillColor(color.cgColor)
            cg.addPath(UIBezierPath(roundedRect: rect, cornerRadius: min(rect.width, rect.height) * 0.45).cgPath)
            cg.fillPath()
            cg.restoreGState()
        }
    }
}

// MARK: - Sculpted Emblem Painter DSL

private struct SculptPainter {
    let cg: CGContext
    let center: CGPoint
    let r: CGFloat
    let spec: MedalPBRMaterialSpec
    let unlocked: Bool

    var gStart: CGPoint { CGPoint(x: center.x - r, y: center.y - r) }
    var gEnd: CGPoint { CGPoint(x: center.x + r, y: center.y + r) }
    var rimColor: UIColor { UIColor.white.withAlphaComponent(unlocked ? 0.56 : 0.16) }

    var heroColors: [UIColor] { unlocked ? [.white, spec.motifBright, spec.motifAccent] : [spec.motifBright, spec.motifDeep] }
    var baseColors: [UIColor] { unlocked ? [.white, spec.motifBright, spec.motifMid, spec.motifDeep] : [spec.motifBright, spec.motifMid, spec.motifDeep] }
    var softColors: [UIColor] { unlocked ? [spec.rimAccent, spec.motifMid, spec.motifDeep] : [spec.motifBright, spec.motifDeep] }

    func pt(_ dx: CGFloat, _ dy: CGFloat) -> CGPoint { CGPoint(x: center.x + dx * r, y: center.y + dy * r) }

    private func locs(for count: Int) -> [CGFloat] {
        switch count {
        case 4: [0, 0.28, 0.68, 1]
        case 3: [0, 0.46, 1]
        default: [0, 1]
        }
    }

    func fill(
        _ path: CGPath, colors: [UIColor]? = nil, start: CGPoint? = nil, end: CGPoint? = nil,
        shadow: CGFloat = 0.14, shadowY: CGFloat = 0.06, rim: CGFloat? = 0.020
    ) {
        let cols = colors ?? baseColors
        if shadow > 0 {
            cg.saveGState()
            cg.setShadow(offset: CGSize(width: 0, height: r * shadowY), blur: r * shadow, color: UIColor.black.withAlphaComponent(0.46).cgColor)
            cg.addPath(path)
            cg.setFillColor((cols.last ?? .black).cgColor)
            cg.fillPath()
            cg.restoreGState()
        }
        cg.saveGState()
        cg.addPath(path)
        cg.clip()
        if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cols.map(\.cgColor) as CFArray, locations: locs(for: cols.count)) {
            cg.drawLinearGradient(g, start: start ?? gStart, end: end ?? gEnd, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }
        cg.restoreGState()
        if let rim { flatStroke(path, width: rim, color: rimColor) }
    }

    func stroke(
        _ path: CGPath, width: CGFloat, colors: [UIColor]? = nil, start: CGPoint? = nil, end: CGPoint? = nil,
        shadow: CGFloat = 0.13, shadowY: CGFloat = 0.05, wireAlpha: CGFloat? = nil, wireWidth: CGFloat? = nil
    ) {
        let stroked = path.copy(strokingWithWidth: r * width, lineCap: .round, lineJoin: .round, miterLimit: 4)
        fill(stroked, colors: colors, start: start, end: end, shadow: shadow, shadowY: shadowY, rim: nil)
        if let wireAlpha {
            flatStroke(path, width: wireWidth ?? (width * 0.19), color: UIColor.white.withAlphaComponent(unlocked ? wireAlpha : 0.14))
        }
    }

    func flatStroke(_ path: CGPath, width: CGFloat, color: UIColor) {
        cg.saveGState()
        cg.addPath(path)
        cg.setStrokeColor(color.cgColor)
        cg.setLineWidth(r * width)
        cg.setLineCap(.round)
        cg.setLineJoin(.round)
        cg.strokePath()
        cg.restoreGState()
    }

    func flatFill(_ path: CGPath, color: UIColor) {
        cg.saveGState()
        cg.addPath(path)
        cg.setFillColor(color.cgColor)
        cg.fillPath()
        cg.restoreGState()
    }

    func arc(center c: CGPoint? = nil, radius rad: CGFloat, start: CGFloat, end: CGFloat) -> CGPath {
        let p = CGMutablePath()
        p.addArc(center: c ?? center, radius: r * rad, startAngle: start, endAngle: end, clockwise: false)
        return p
    }

    func pill(dx: CGFloat, dy: CGFloat, w: CGFloat, h: CGFloat, cornerRatio: CGFloat = 0.5) -> (CGPath, CGRect) {
        let rect = CGRect(x: center.x + dx * r - w * r * 0.5, y: center.y + dy * r - h * r * 0.5, width: w * r, height: h * r)
        return (UIBezierPath(roundedRect: rect, cornerRadius: min(rect.width, rect.height) * cornerRatio).cgPath, rect)
    }

    func starPath(at c: CGPoint, points: Int, outer: CGFloat, inner: CGFloat, mid: CGFloat? = nil, startAngle: CGFloat = 0) -> CGPath {
        let p = UIBezierPath()
        let count = points * 2
        for i in 0..<count {
            let a = startAngle + CGFloat(i) * (.pi / CGFloat(points))
            let rad: CGFloat = if let mid, i.isMultiple(of: 4) { outer } else if let mid, i.isMultiple(of: 2) { mid } else if i.isMultiple(of: 2) { outer } else { inner }
            let q = CGPoint(x: c.x + cos(a) * rad * r, y: c.y + sin(a) * rad * r)
            if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
        }
        p.close()
        return p.cgPath
    }

    func diamondPath(at c: CGPoint, radius rad: CGFloat) -> CGPath {
        let d = rad * r
        let p = UIBezierPath()
        p.move(to: CGPoint(x: c.x, y: c.y - d))
        p.addLine(to: CGPoint(x: c.x + d, y: c.y))
        p.addLine(to: CGPoint(x: c.x, y: c.y + d))
        p.addLine(to: CGPoint(x: c.x - d, y: c.y))
        p.close()
        return p.cgPath
    }

    func dot(at c: CGPoint, radius rad: CGFloat, color: UIColor? = nil) {
        let d = rad * r
        flatFill(UIBezierPath(ovalIn: CGRect(x: c.x - d, y: c.y - d, width: d * 2, height: d * 2)).cgPath,
                 color: color ?? (unlocked ? .white : spec.motifBright))
    }

    func ring(at c: CGPoint? = nil, radius rad: CGFloat, width: CGFloat, alpha: CGFloat) {
        let o = c ?? center, d = rad * r
        flatStroke(UIBezierPath(ovalIn: CGRect(x: o.x - d, y: o.y - d, width: d * 2, height: d * 2)).cgPath,
                   width: width, color: UIColor.white.withAlphaComponent(unlocked ? alpha : alpha * 0.45))
    }

    func sampledCurve(steps: Int = 48, _ fn: (CGFloat) -> CGPoint) -> CGPath {
        let p = CGMutablePath()
        for s in 0...steps {
            let q = fn(CGFloat(s) / CGFloat(steps))
            if s == 0 { p.move(to: q) } else { p.addLine(to: q) }
        }
        return p
    }
}

// MARK: - 3D SceneKit PBR Medal Factory

private enum Medal3DSceneFactory {
    static func bezierPath(for shape: MilestoneShape, radius r: CGFloat, flatness: CGFloat = 0.0015) -> UIBezierPath {
        let path = UIBezierPath()
        switch shape {
        case .hexagon: addRoundedPolygon(to: path, radius: r, sides: 6, cornerRadius: r * 0.24, rotation: .pi / 2)
        case .octagon: addRoundedPolygon(to: path, radius: r, sides: 8, cornerRadius: r * 0.18, rotation: .pi / 8)
        case .diamond: addRoundedPolygon(to: path, radius: r * 1.03, sides: 4, cornerRadius: r * 0.34, rotation: 0)
        case .shield:
            path.move(to: CGPoint(x: 0, y: r * 0.96))
            path.addCurve(to: CGPoint(x: r * 0.90, y: r * 0.22), controlPoint1: CGPoint(x: r * 0.56, y: r * 0.94), controlPoint2: CGPoint(x: r * 0.92, y: r * 0.68))
            path.addCurve(to: CGPoint(x: 0, y: -r), controlPoint1: CGPoint(x: r * 0.88, y: -r * 0.38), controlPoint2: CGPoint(x: r * 0.44, y: -r * 0.80))
            path.addCurve(to: CGPoint(x: -r * 0.90, y: r * 0.22), controlPoint1: CGPoint(x: -r * 0.44, y: -r * 0.80), controlPoint2: CGPoint(x: -r * 0.88, y: -r * 0.38))
            path.addCurve(to: CGPoint(x: 0, y: r * 0.96), controlPoint1: CGPoint(x: -r * 0.92, y: r * 0.68), controlPoint2: CGPoint(x: -r * 0.56, y: r * 0.94))
            path.close()
        case .scallop:
            let steps = flatness > 0.005 ? 72 : 160
            for i in 0...steps {
                let a = CGFloat(i) / CGFloat(steps) * .pi * 2 + .pi / 2
                let pt = CGPoint(x: cos(a) * r * (0.92 + 0.08 * cos(a * 12)), y: sin(a) * r * (0.92 + 0.08 * cos(a * 12)))
                if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
            }
            path.close()
        case .disc:
            path.append(UIBezierPath(ovalIn: CGRect(x: -r * 0.96, y: -r * 0.96, width: r * 1.92, height: r * 1.92)))
        }
        path.flatness = flatness
        return path
    }

    private static func addRoundedPolygon(to path: UIBezierPath, radius: CGFloat, sides: Int, cornerRadius: CGFloat, rotation: CGFloat) {
        let pts = (0..<sides).map { i -> CGPoint in
            let a = rotation + CGFloat(i) * (.pi * 2) / CGFloat(sides)
            return CGPoint(x: cos(a) * radius, y: sin(a) * radius)
        }
        for i in 0..<sides {
            let prev = pts[(i - 1 + sides) % sides], curr = pts[i], next = pts[(i + 1) % sides]
            let dx1 = prev.x - curr.x, dy1 = prev.y - curr.y, dx2 = next.x - curr.x, dy2 = next.y - curr.y
            let l1 = hypot(dx1, dy1), l2 = hypot(dx2, dy2), cr = min(cornerRadius, l1 * 0.38, l2 * 0.38)
            let p1 = CGPoint(x: curr.x + dx1 / l1 * cr, y: curr.y + dy1 / l1 * cr)
            let p2 = CGPoint(x: curr.x + dx2 / l2 * cr, y: curr.y + dy2 / l2 * cr)
            if i == 0 { path.move(to: p1) } else { path.addLine(to: p1) }
            path.addQuadCurve(to: p2, controlPoint: curr)
        }
        path.close()
    }

    private static func pbrMaterial(diffuse: Any, metalness: CGFloat, roughness: CGFloat, clearCoat: CGFloat = 0, emission: UIImage? = nil) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = diffuse
        m.metalness.contents = metalness
        m.roughness.contents = roughness
        m.clearCoat.contents = clearCoat
        if clearCoat > 0 { m.clearCoatRoughness.contents = 0.18 }
        if let emission { m.emission.contents = emission; m.emission.intensity = 1.12 }
        return m
    }

    static func makeLightingScene() -> SCNScene {
        let scene = SCNScene()
        scene.background.contents = UIColor.clear
        scene.lightingEnvironment.contents = MedalStudioTextures.environmentMap
        scene.lightingEnvironment.intensity = 1.15

        let cam = SCNNode()
        cam.camera = SCNCamera()
        cam.camera?.fieldOfView = 34; cam.camera?.zNear = 0.1; cam.camera?.zFar = 30
        cam.position = SCNVector3(0, 0, 3.58)
        scene.rootNode.addChildNode(cam)

        for (intensity, color, euler) in [
            (680.0 as CGFloat, UIColor(white: 1, alpha: 1), SCNVector3(-0.62, -0.58, 0)),
            (420.0 as CGFloat, UIColor(red: 0.86, green: 0.92, blue: 1, alpha: 1), SCNVector3(0.48, 0.78, 0)),
        ] {
            let light = SCNNode()
            light.light = SCNLight()
            light.light?.type = .directional; light.light?.intensity = intensity; light.light?.color = color
            light.eulerAngles = euler
            scene.rootNode.addChildNode(light)
        }
        return scene
    }

    static func makeScene(for milestone: ListeningMilestone, frontOnly: Bool = false, texturePixels: CGFloat = 768) -> (scene: SCNScene, medalNode: SCNNode) {
        let scene = makeLightingScene()
        let medal = makeMedalNode(for: milestone, frontOnly: frontOnly, texturePixels: texturePixels)
        scene.rootNode.addChildNode(medal)
        return (scene, medal)
    }

    static func makeMedalNode(for milestone: ListeningMilestone, frontOnly: Bool = false, texturePixels: CGFloat = 768) -> SCNNode {
        let spec = MedalPBRMaterialSpec.resolve(milestone.metal, unlocked: milestone.unlocked)
        let root = SCNNode()
        let flat: CGFloat = frontOnly ? 0.014 : 0.0015

        let outer = SCNShape(path: bezierPath(for: milestone.shape, radius: 1.0, flatness: flat), extrusionDepth: 0.24)
        outer.chamferRadius = 0.068; outer.chamferMode = frontOnly ? .front : .both
        let bodyMat = pbrMaterial(diffuse: spec.bodyColor, metalness: spec.metalness, roughness: milestone.unlocked ? 0.24 : spec.roughness, clearCoat: milestone.unlocked ? 0.28 : 0.08)
        let rimMat = pbrMaterial(diffuse: spec.bodyColor, metalness: min(0.96, spec.metalness), roughness: milestone.unlocked ? 0.18 : 0.42, clearCoat: milestone.unlocked ? 0.30 : 0.08)
        outer.materials = [bodyMat, bodyMat, rimMat, rimMat, rimMat]
        root.addChildNode(SCNNode(geometry: outer))

        let innerPath = bezierPath(for: milestone.shape, radius: 0.845, flatness: flat)
        let bevelMat = pbrMaterial(diffuse: spec.rimAccent, metalness: 0.92, roughness: 0.20)

        let front = SCNShape(path: innerPath, extrusionDepth: 0.028)
        front.chamferRadius = 0.014; front.chamferMode = .front
        let (frontDiff, frontEmis) = renderFrontTextures(for: milestone, spec: spec, pixels: texturePixels)
        let frontMat = pbrMaterial(diffuse: frontDiff, metalness: milestone.unlocked ? 0.14 : 0.10, roughness: milestone.unlocked ? 0.66 : 0.78, emission: frontEmis)
        front.materials = [frontMat, bevelMat, bevelMat, bevelMat, bevelMat]
        let frontNode = SCNNode(geometry: front)
        frontNode.position = SCNVector3(0, 0, 0.112)
        root.addChildNode(frontNode)

        if !frontOnly {
            let back = SCNShape(path: innerPath, extrusionDepth: 0.022)
            back.chamferRadius = 0.012; back.chamferMode = .front
            let backMat = pbrMaterial(diffuse: renderBackTexture(for: milestone, spec: spec, pixels: texturePixels), metalness: milestone.unlocked ? 0.36 : 0.26, roughness: milestone.unlocked ? 0.58 : 0.68)
            back.materials = [backMat, bevelMat, bevelMat, bevelMat, bevelMat]
            let backNode = SCNNode(geometry: back)
            backNode.position = SCNVector3(0, 0, -0.112)
            backNode.eulerAngles = SCNVector3(0, Float.pi, 0)
            root.addChildNode(backNode)
        }

        return root
    }

    private static func shapeScale(_ shape: MilestoneShape, includeScallop: Bool = true) -> CGFloat {
        switch shape {
        case .diamond: 0.84
        case .shield: 0.88
        case .scallop where includeScallop: 0.94
        default: 1.0
        }
    }

    private static func medalBadgeTag(for m: ListeningMilestone) -> String {
        if !m.unlocked && m.progress > 0 { return "\(Int((m.progress * 100).rounded()))%" }
        if m.badgeUnit.isEmpty { return m.badgeNum }
        if m.badgeNum.hasPrefix("×") { return "\(m.badgeUnit) \(m.badgeNum)" }
        if m.badgeUnit == "AM" || m.badgeUnit == "PM" { return "\(m.badgeNum):00 \(m.badgeUnit)" }
        return "\(m.badgeNum) \(m.badgeUnit)"
    }

    private static func renderFrontTextures(for m: ListeningMilestone, spec: MedalPBRMaterialSpec, pixels px: CGFloat = 768) -> (UIImage, UIImage?) {
        let size = CGSize(width: px, height: px), center = CGPoint(x: px * 0.5, y: px * 0.5)
        let dishR = px * 0.49, sc = shapeScale(m.shape), textScale = px / 768.0

        let diffuse = UIGraphicsImageRenderer(size: size).image { ctx in
            let cg = ctx.cgContext
            let dishCols = [(m.unlocked ? spec.enamelMid : spec.enamelTop).cgColor, spec.enamelTop.cgColor, spec.enamelBottom.cgColor]
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: dishCols as CFArray, locations: [0, 0.56, 1]) {
                cg.drawRadialGradient(g, startCenter: CGPoint(x: px * 0.38, y: px * 0.32), startRadius: px * 0.03, endCenter: center, endRadius: px * 0.56, options: [.drawsAfterEndLocation])
            }
            for i in 1...5 {
                let rr = dishR * (0.30 + CGFloat(i) * 0.135) * sc
                cg.setStrokeColor(UIColor.white.withAlphaComponent(m.unlocked ? max(0.035, 0.105 - CGFloat(i) * 0.013) : 0.04).cgColor)
                cg.setLineWidth(px * 0.0038)
                cg.strokeEllipse(in: CGRect(x: center.x - rr, y: center.y - rr, width: rr * 2, height: rr * 2))
            }
            if let sheen = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor.white.withAlphaComponent(m.unlocked ? 0.19 : 0.06).cgColor, UIColor.clear.cgColor] as CFArray, locations: [0, 1]) {
                let s0 = CGPoint(x: px * 0.18, y: px * 0.18)
                cg.drawRadialGradient(sheen, startCenter: s0, startRadius: 0, endCenter: s0, endRadius: px * 0.56, options: [])
            }
            if !m.unlocked {
                let ringR = dishR * 0.78 * sc
                cg.setStrokeColor(UIColor.white.withAlphaComponent(0.11).cgColor)
                cg.setLineWidth(px * 0.017)
                cg.strokeEllipse(in: CGRect(x: center.x - ringR, y: center.y - ringR, width: ringR * 2, height: ringR * 2))
                if m.progress > 0.005 {
                    cg.setStrokeColor(MedalPBRMaterialSpec.progressUIColor(for: m.metal).withAlphaComponent(0.78).cgColor)
                    cg.setLineCap(.round)
                    cg.addArc(center: center, radius: ringR, startAngle: -.pi / 2, endAngle: -.pi / 2 + .pi * 2 * CGFloat(m.progress), clockwise: false)
                    cg.strokePath()
                }
            }

            let painter = SculptPainter(cg: cg, center: CGPoint(x: center.x, y: center.y - dishR * 0.13 * sc), r: dishR * 0.56 * sc, spec: spec, unlocked: m.unlocked)
            drawSculptedEmblem(for: m, p: painter)

            let numY = center.y + dishR * 0.455 * sc, ruleHalf = dishR * 0.34 * sc
            cg.setStrokeColor(UIColor.white.withAlphaComponent(m.unlocked ? 0.24 : 0.10).cgColor)
            cg.setLineWidth(px * 0.0032)
            cg.move(to: CGPoint(x: center.x - ruleHalf, y: numY - dishR * 0.145 * sc))
            cg.addLine(to: CGPoint(x: center.x + ruleHalf, y: numY - dishR * 0.145 * sc))
            cg.strokePath()

            let tag = medalBadgeTag(for: m)
            let fSize: CGFloat = (tag.count >= 8 ? 58 : tag.count >= 6 ? 66 : 74) * sc * textScale
            drawMetallicText(tag, font: roundedFont(size: fSize, weight: .heavy), in: cg,
                             center: CGPoint(x: center.x, y: numY + px * 0.008),
                             topColor: spec.textTop, bottomColor: spec.textBottom, shadowAlpha: m.unlocked ? 0.68 : 0.48)
        }

        let emission: UIImage? = (m.unlocked || m.progress <= 0.005) ? nil : UIGraphicsImageRenderer(size: size).image { ctx in
            let cg = ctx.cgContext
            cg.setFillColor(UIColor.black.cgColor); cg.fill(CGRect(origin: .zero, size: size))
            cg.setStrokeColor(MedalPBRMaterialSpec.progressUIColor(for: m.metal).withAlphaComponent(0.72).cgColor)
            cg.setLineWidth(px * 0.015); cg.setLineCap(.round)
            cg.addArc(center: center, radius: dishR * 0.78 * sc, startAngle: -.pi / 2, endAngle: -.pi / 2 + .pi * 2 * CGFloat(m.progress), clockwise: false)
            cg.strokePath()
        }
        return (diffuse, emission)
    }

    private static func renderBackTexture(for m: ListeningMilestone, spec: MedalPBRMaterialSpec, pixels px: CGFloat = 768) -> UIImage {
        let size = CGSize(width: px, height: px), center = CGPoint(x: px * 0.5, y: px * 0.5)
        let sc = shapeScale(m.shape, includeScallop: false) * (px / 768.0)
        let dateText = m.achievedDate.map(L10n.dateYMD) ?? "\(Int((m.progress * 100).rounded()))%"

        return UIGraphicsImageRenderer(size: size).image { ctx in
            let cg = ctx.cgContext
            let cols = [UIColor(red: 0.18, green: 0.20, blue: 0.25, alpha: 1).cgColor,
                        UIColor(red: 0.10, green: 0.11, blue: 0.15, alpha: 1).cgColor,
                        UIColor(red: 0.06, green: 0.07, blue: 0.10, alpha: 1).cgColor]
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cols as CFArray, locations: [0, 0.62, 1]) {
                cg.drawRadialGradient(g, startCenter: CGPoint(x: px * 0.38, y: px * 0.34), startRadius: 12, endCenter: center, endRadius: px * 0.56, options: [.drawsAfterEndLocation])
            }
            for step in stride(from: px * 0.09, to: px * 0.46, by: px * 0.022) {
                cg.setStrokeColor(UIColor.white.withAlphaComponent(0.035).cgColor); cg.setLineWidth(1.5)
                cg.strokeEllipse(in: CGRect(x: center.x - step, y: center.y - step, width: step * 2, height: step * 2))
            }
            let ringR = px * 0.38 * sc
            cg.setStrokeColor(spec.rimAccent.withAlphaComponent(0.32).cgColor); cg.setLineWidth(2.6)
            cg.strokeEllipse(in: CGRect(x: center.x - ringR, y: center.y - ringR, width: ringR * 2, height: ringR * 2))

            func drawCentered(_ text: String, y: CGFloat, font: UIFont, color: UIColor, kern: CGFloat = 0) {
                let s = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color, .kern: kern])
                let sz = s.size()
                s.draw(at: CGPoint(x: center.x - sz.width * 0.5, y: y - sz.height * 0.5))
            }
            drawCentered("RESONANCE", y: px * 0.32, font: roundedFont(size: 34 * sc, weight: .bold), color: UIColor.white.withAlphaComponent(0.56), kern: 5.0)
            cg.setFillColor(spec.rimAccent.withAlphaComponent(0.32).cgColor)
            cg.fill(CGRect(x: center.x - 90 * sc, y: px * 0.405, width: 180 * sc, height: 2.5))
            drawCentered(dateText, y: px * 0.515, font: roundedFont(size: 60 * sc, weight: .heavy), color: UIColor.white.withAlphaComponent(0.96))
            drawCentered(m.engraving, y: px * 0.65, font: roundedFont(size: 34 * sc, weight: .semibold), color: spec.motifBright.withAlphaComponent(m.unlocked ? 0.92 : 0.52), kern: 1.8)
        }
    }

    private static func roundedFont(size: CGFloat, weight: UIFont.Weight) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        return base.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: size) } ?? base
    }

    private static func drawMetallicText(_ text: String, font: UIFont, in cg: CGContext, center: CGPoint, topColor: UIColor, bottomColor: UIColor, shadowAlpha: CGFloat) {
        let str = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: UIColor.white])
        let sz = str.size(), pt = CGPoint(x: center.x - sz.width * 0.5, y: center.y - sz.height * 0.5)
        NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: UIColor.black.withAlphaComponent(shadowAlpha)]).draw(at: CGPoint(x: pt.x, y: pt.y + 6))
        if let mask = UIGraphicsImageRenderer(size: sz).image(actions: { _ in str.draw(at: .zero) }).cgImage {
            cg.saveGState()
            let rect = CGRect(origin: pt, size: sz)
            cg.translateBy(x: 0, y: rect.minY + rect.maxY); cg.scaleBy(x: 1, y: -1); cg.clip(to: rect, mask: mask)
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [bottomColor.cgColor, topColor.cgColor] as CFArray, locations: [0, 1]) {
                cg.drawLinearGradient(g, start: CGPoint(x: rect.midX, y: rect.minY), end: CGPoint(x: rect.midX, y: rect.maxY), options: [])
            }
            cg.restoreGState()
        }
    }

    // MARK: - Bespoke Sculpted 3D Ribbon Emblems (All 23 Glyphs / 42 Milestones)

    private static func drawSculptedEmblem(for m: ListeningMilestone, p: SculptPainter) {
        let spec = p.spec, u = p.unlocked
        switch m.glyph {
        case .wave:
            for (idx, (bx, bh)) in zip([-0.56, -0.28, 0.0, 0.28, 0.56] as [CGFloat], [0.36, 0.72, 0.98, 0.68, 0.34] as [CGFloat]).enumerated() {
                let (pill, rc) = p.pill(dx: bx, dy: -0.05, w: 0.165, h: bh)
                let cols: [UIColor] = u ? [idx == 2 ? .white : spec.motifBright, idx.isMultiple(of: 2) ? spec.motifAccent : spec.motifMid, spec.enamelTop] : [spec.motifBright, spec.motifDeep]
                p.fill(pill, colors: cols, start: CGPoint(x: rc.minX, y: rc.minY), end: CGPoint(x: rc.maxX, y: rc.maxY), rim: 0.018)
            }
            let ribbon = p.sampledCurve { t in
                let a = 0.14 + t * (.pi - 0.26), ex = cos(a) * 0.88, ey = sin(a) * 0.32, tilt: CGFloat = -0.24
                return p.pt(ex * cos(tilt) - ey * sin(tilt), -0.02 + ex * sin(tilt) + ey * cos(tilt))
            }
            p.stroke(ribbon, width: 0.105, shadow: 0.12, wireAlpha: 0.58, wireWidth: 0.024)

        case .flame:
            for (rad, s, e, lw, top, bot): (CGFloat, CGFloat, CGFloat, CGFloat, UIColor, UIColor) in [
                (0.76, -.pi * 0.76, .pi * 0.72, 0.145, spec.rimAccent, spec.motifMid),
                (0.54, -.pi * 0.45, .pi * 0.96, 0.128, spec.motifBright, spec.motifAccent),
                (0.33, -.pi * 0.88, .pi * 0.45, 0.110, .white, spec.motifBright),
            ] {
                let d = p.r * rad
                p.stroke(p.arc(radius: rad, start: s, end: e), width: lw, colors: u ? [top, bot] : [spec.motifBright, spec.motifDeep],
                         start: CGPoint(x: p.center.x - d, y: p.center.y - d), end: CGPoint(x: p.center.x + d, y: p.center.y + d))
                p.flatStroke(p.arc(radius: rad, start: s + 0.14, end: e - 0.14), width: lw * 0.18, color: UIColor.white.withAlphaComponent(u ? 0.44 : 0.12))
            }

        case .earSafe:
            for dir in [-1.0 as CGFloat, 1.0] {
                for k in 0..<2 {
                    let s: CGFloat = dir > 0 ? -0.95 : .pi - 0.95
                    p.stroke(p.arc(center: p.pt(dir * 0.08, 0), radius: 0.64 - CGFloat(k) * 0.22, start: s, end: s + 1.90),
                             width: 0.14 - CGFloat(k) * 0.02, shadowY: 0.06)
                }
            }
            let (pearl, _) = p.pill(dx: 0, dy: 0, w: 0.36, h: 0.36)
            p.fill(pearl, shadow: 0.12, shadowY: 0.05, rim: 0.022)

        case .shieldCheck:
            for dir in [-1.0 as CGFloat, 1.0] {
                let s: CGFloat = dir > 0 ? -1.02 : .pi - 1.02
                p.stroke(p.arc(radius: 0.68, start: s, end: s + 2.04), width: 0.115, shadow: 0.12)
            }
            let check = CGMutablePath()
            check.move(to: p.pt(-0.30, 0.02)); check.addLine(to: p.pt(-0.06, 0.28)); check.addLine(to: p.pt(0.36, -0.24))
            p.stroke(check, width: 0.145, colors: p.heroColors, shadow: 0.14, shadowY: 0.06, wireAlpha: 0.55, wireWidth: 0.026)

        case .feather:
            let leaf = UIBezierPath()
            leaf.move(to: p.pt(-0.42, 0.44))
            leaf.addCurve(to: p.pt(0.46, -0.46), controlPoint1: p.pt(-0.48, -0.24), controlPoint2: p.pt(0.02, -0.54))
            leaf.addCurve(to: p.pt(-0.42, 0.44), controlPoint1: p.pt(0.48, 0.08), controlPoint2: p.pt(0.06, 0.48))
            leaf.close()
            p.fill(leaf.cgPath, shadow: 0.15, rim: 0.022)
            let spine = CGMutablePath()
            spine.move(to: p.pt(-0.54, 0.56)); spine.addQuadCurve(to: p.pt(0.36, -0.36), control: p.pt(-0.08, 0.04))
            p.flatStroke(spine, width: 0.055, color: UIColor.white.withAlphaComponent(u ? 0.85 : 0.30))

        case .headphones:
            if m.id.hasPrefix("brand") || m.id == "gear5" || m.id == "crossBrand3" {
                let rad: CGFloat = 0.33, sp: CGFloat = 0.27
                for (dx, dy, accent): (CGFloat, CGFloat, Bool) in [(0, -sp * 0.94, true), (-sp * 0.92, sp * 0.62, false), (sp * 0.92, sp * 0.62, false)] {
                    let c = p.pt(dx, dy), d = rad * p.r
                    let ring = UIBezierPath(ovalIn: CGRect(x: c.x - d, y: c.y - d, width: d * 2, height: d * 2)).cgPath
                    p.stroke(ring, width: 0.132, colors: u ? [.white, accent ? spec.motifAccent : spec.rimAccent, spec.motifDeep] : [spec.motifBright, spec.motifDeep],
                             start: CGPoint(x: c.x - d, y: c.y - d), end: CGPoint(x: c.x + d, y: c.y + d))
                    p.flatStroke(p.arc(center: c, radius: rad, start: -.pi * 0.82, end: -.pi * 0.16), width: 0.024, color: UIColor.white.withAlphaComponent(u ? 0.58 : 0.15))
                }
                p.flatFill(p.diamondPath(at: p.center, radius: 0.125), color: u ? .white : spec.motifBright)
            } else {
                p.stroke(p.arc(center: p.pt(0, 0.10), radius: 0.56, start: .pi * 1.06, end: .pi * 1.94), width: 0.13, shadowY: 0.06)
                for dir in [-1.0 as CGFloat, 1.0] {
                    let (cup, rc) = p.pill(dx: dir * 0.52, dy: 0.16, w: 0.27, h: 0.44, cornerRatio: 0.48)
                    p.fill(cup, start: CGPoint(x: rc.minX, y: rc.minY), end: CGPoint(x: rc.maxX, y: rc.maxY), shadow: 0.13)
                }
                let pulse = CGMutablePath()
                for i in -1...1 {
                    let hh: CGFloat = i == 0 ? 0.14 : 0.08
                    pulse.move(to: p.pt(CGFloat(i) * 0.12, 0.16 - hh)); pulse.addLine(to: p.pt(CGFloat(i) * 0.12, 0.16 + hh))
                }
                p.flatStroke(pulse, width: 0.055, color: u ? spec.motifBright : spec.motifMid)
            }

        case .crown:
            let crown = UIBezierPath()
            for (i, q) in [(-0.56, 0.24), (-0.66, -0.22), (-0.24, 0.04), (0.0, -0.44), (0.24, 0.04), (0.66, -0.22), (0.56, 0.24)].enumerated() {
                if i == 0 { crown.move(to: p.pt(q.0, q.1)) } else { crown.addLine(to: p.pt(q.0, q.1)) }
            }
            crown.close()
            p.fill(crown.cgPath, rim: 0.022)
            p.fill(p.pill(dx: 0, dy: 0.375, w: 1.12, h: 0.13).0, shadow: 0.10, shadowY: 0.04, rim: nil)

        case .moon:
            p.flatStroke(p.arc(radius: 0.72, start: -0.52, end: 1.35), width: 0.048, color: spec.motifBright.withAlphaComponent(u ? 0.36 : 0.14))
            let crescent = UIBezierPath()
            crescent.addArc(withCenter: p.pt(-0.05, 0), radius: 0.56 * p.r, startAngle: 0.38, endAngle: .pi * 2 - 0.92, clockwise: true)
            crescent.addArc(withCenter: p.pt(0.20, -0.16), radius: 0.44 * p.r, startAngle: .pi * 2 - 1.28, endAngle: 0.88, clockwise: false)
            crescent.close()
            p.fill(crescent.cgPath, shadow: 0.15)
            p.flatFill(p.starPath(at: p.pt(0.34, -0.30), points: 4, outer: 0.18, inner: 0.058), color: u ? .white : spec.motifBright)

        case .sun:
            let hy: CGFloat = 0.22
            for i in 0..<5 {
                let a = -.pi * 0.88 + CGFloat(i) * (.pi * 0.76 / 4)
                let ray = CGMutablePath()
                ray.move(to: p.pt(cos(a) * 0.48, hy + sin(a) * 0.48)); ray.addLine(to: p.pt(cos(a) * 0.74, hy + sin(a) * 0.74))
                p.stroke(ray, width: 0.095, shadow: 0.10, shadowY: 0.04)
            }
            let dome = UIBezierPath()
            dome.addArc(withCenter: p.pt(0, hy), radius: 0.36 * p.r, startAngle: .pi, endAngle: 0, clockwise: true)
            dome.close()
            p.fill(dome.cgPath, shadow: 0.13, shadowY: 0.05, rim: nil)
            p.fill(p.pill(dx: 0, dy: hy + 0.14, w: 1.36, h: 0.12).0, shadow: 0.10, shadowY: 0.04, rim: nil)

        case .bolt:
            let bolt = UIBezierPath()
            for (i, q) in [(0.14, -0.60), (-0.38, 0.06), (-0.02, 0.06), (-0.16, 0.60), (0.38, -0.06), (0.02, -0.06)].enumerated() {
                if i == 0 { bolt.move(to: p.pt(q.0, q.1)) } else { bolt.addLine(to: p.pt(q.0, q.1)) }
            }
            bolt.close()
            p.fill(bolt.cgPath)

        case .clock:
            p.ring(radius: 0.62, width: 0.115, alpha: 0.16)
            p.stroke(p.arc(radius: 0.62, start: -.pi * 0.5, end: .pi * 0.95), width: 0.13)
            let hands = CGMutablePath()
            hands.move(to: p.pt(0, -0.36)); hands.addLine(to: p.center); hands.addLine(to: p.pt(0.28, 0.14))
            p.stroke(hands, width: 0.095, colors: u ? [.white, spec.motifBright] : [spec.motifBright, spec.motifMid], shadow: 0.10, shadowY: 0.04)
            p.dot(at: p.center, radius: 0.10)

        case .footprint:
            let trail = CGMutablePath()
            trail.move(to: p.pt(-0.62, 0.44)); trail.addQuadCurve(to: p.pt(0.60, -0.44), control: p.pt(-0.10, -0.16))
            p.flatStroke(trail, width: 0.042, color: spec.motifBright.withAlphaComponent(u ? 0.30 : 0.12))
            for (dx, dy, sc, rot, hero): (CGFloat, CGFloat, CGFloat, CGFloat, Bool) in [(-0.42, 0.32, 0.78, 0.66, false), (0, 0.02, 0.90, 0.72, false), (0.42, -0.28, 1.02, 0.78, true)] {
                let c = p.pt(dx, dy), xf = CGAffineTransform(translationX: c.x, y: c.y).rotated(by: rot)
                let hw = 0.22 * sc * p.r, hh = 0.14 * sc * p.r
                let chev = CGMutablePath()
                chev.move(to: CGPoint(x: -hw, y: hh), transform: xf)
                chev.addQuadCurve(to: CGPoint(x: hw, y: hh), control: CGPoint(x: 0, y: -hh * 1.45), transform: xf)
                p.stroke(chev, width: 0.135 * sc, colors: hero ? p.heroColors : p.softColors,
                         start: CGPoint(x: c.x - hw, y: c.y - hw), end: CGPoint(x: c.x + hw, y: c.y + hw))
                let ridge = CGMutablePath()
                ridge.move(to: CGPoint(x: -hw * 0.64, y: hh * 0.42), transform: xf)
                ridge.addQuadCurve(to: CGPoint(x: hw * 0.64, y: hh * 0.42), control: CGPoint(x: 0, y: -hh * 0.96), transform: xf)
                p.flatStroke(ridge, width: 0.022 * sc, color: UIColor.white.withAlphaComponent(u ? (hero ? 0.68 : 0.42) : 0.14))
            }
            p.dot(at: p.pt(0.60, -0.46), radius: 0.075)

        case .calendar:
            let (tile, tr) = p.pill(dx: 0, dy: 0.10, w: 1.24, h: 1.04, cornerRatio: 0.19)
            p.fill(tile, colors: [spec.enamelMid.withAlphaComponent(0.75), spec.enamelBottom], start: CGPoint(x: tr.minX, y: tr.minY), end: CGPoint(x: tr.maxX, y: tr.maxY), rim: nil)
            p.cg.saveGState(); p.cg.addPath(tile); p.cg.clip()
            let hdr = CGRect(x: tr.minX, y: tr.minY, width: tr.width, height: 0.27 * p.r)
            p.fill(UIBezierPath(rect: hdr).cgPath, colors: p.heroColors, start: CGPoint(x: hdr.minX, y: hdr.minY), end: CGPoint(x: hdr.maxX, y: hdr.maxY), shadow: 0, rim: nil)
            p.cg.restoreGState()
            p.stroke(tile, width: 0.095, shadow: 0.10, shadowY: 0.04)
            p.flatStroke(tile, width: 0.018, color: p.rimColor)
            for dir in [-1.0 as CGFloat, 1.0] {
                let (ring, rr) = p.pill(dx: dir * 0.31, dy: -0.43, w: 0.135, h: 0.30)
                p.fill(ring, colors: u ? [.white, spec.motifBright, spec.motifMid] : [spec.motifBright, spec.motifDeep],
                       start: CGPoint(x: rr.minX, y: rr.minY), end: CGPoint(x: rr.maxX, y: rr.maxY), shadow: 0.09, shadowY: 0.04, rim: 0.016)
            }
            for row in 0..<2 {
                for col in -1...1 {
                    let (dot, dr) = p.pill(dx: CGFloat(col) * 0.31, dy: 0.08 + CGFloat(row) * 0.28, w: 0.175, h: 0.175, cornerRatio: 0.32)
                    let cols: [UIColor] = u ? (row == 1 && col == 1 ? [.white, spec.rimAccent, spec.motifAccent] : [spec.motifBright, spec.motifMid, spec.motifDeep]) : [spec.motifBright, spec.motifDeep]
                    p.fill(dot, colors: cols, start: CGPoint(x: dr.minX, y: dr.minY), end: CGPoint(x: dr.maxX, y: dr.maxY), shadow: 0.06, shadowY: 0.03, rim: 0.015)
                }
            }

        case .pause:
            for dir in [-1.0 as CGFloat, 1.0] {
                let s: CGFloat = dir > 0 ? -.pi * 0.32 : .pi * 0.68
                p.stroke(p.arc(radius: 0.72, start: s, end: s + .pi * 0.64), width: 0.078, colors: p.softColors, shadow: 0.11)
                p.flatStroke(p.arc(radius: 0.72, start: s + 0.12, end: s + .pi * 0.64 - 0.12), width: 0.018, color: UIColor.white.withAlphaComponent(u ? 0.44 : 0.12))
                let (bar, rc) = p.pill(dx: dir * 0.24, dy: 0, w: 0.24, h: 0.86, cornerRatio: 0.46)
                p.fill(bar, start: CGPoint(x: rc.minX, y: rc.minY), end: CGPoint(x: rc.maxX, y: rc.maxY))
                let hi = CGRect(x: rc.minX + rc.width * 0.22, y: rc.minY + rc.height * 0.14, width: rc.width * 0.14, height: rc.height * 0.72)
                p.flatFill(UIBezierPath(roundedRect: hi, cornerRadius: hi.width * 0.5).cgPath, color: UIColor.white.withAlphaComponent(u ? 0.50 : 0.14))
            }

        case .balance:
            p.stroke(p.arc(center: p.pt(0, 0.06), radius: 0.62, start: -.pi * 0.78, end: -.pi * 0.22), width: 0.080, colors: p.softColors, shadow: 0.11, wireAlpha: 0.42, wireWidth: 0.018)
            p.stroke(p.arc(center: p.pt(0, -0.06), radius: 0.62, start: .pi * 0.22, end: .pi * 0.78), width: 0.080, colors: p.softColors, shadow: 0.11, wireAlpha: 0.42, wireWidth: 0.018)
            p.fill(p.pill(dx: 0, dy: 0, w: 1.48, h: 0.11).0, shadow: 0.12, shadowY: 0.05, rim: 0.018)
            for (dx, bh): (CGFloat, CGFloat) in [(-0.52, 0.26), (-0.34, 0.40), (0.34, 0.40), (0.52, 0.26)] {
                let (rib, rc) = p.pill(dx: dx, dy: 0, w: 0.095, h: bh)
                p.fill(rib, start: CGPoint(x: rc.minX, y: rc.minY), end: CGPoint(x: rc.maxX, y: rc.maxY), shadow: 0.09, shadowY: 0.04, rim: 0.016)
            }
            p.fill(p.diamondPath(at: p.center, radius: 0.26), colors: p.heroColors, shadow: 0.14, shadowY: 0.05, rim: 0.022)
            p.flatFill(p.diamondPath(at: p.center, radius: 0.11), color: u ? .white : spec.motifBright)

        case .dualForm:
            let link = CGMutablePath()
            link.move(to: p.pt(-0.56, 0.42))
            link.addCurve(to: p.pt(0.58, -0.36), control1: p.pt(-0.06, 0.62), control2: p.pt(0.06, -0.58))
            p.stroke(link, width: 0.082, colors: p.softColors, shadow: 0.11, wireAlpha: 0.44, wireWidth: 0.018)
            p.stroke(p.arc(center: p.pt(-0.18, 0.06), radius: 0.46, start: .pi * 1.02, end: .pi * 1.56), width: 0.105, shadow: 0.12)
            let (cup, cr) = p.pill(dx: -0.49, dy: 0.08, w: 0.28, h: 0.46, cornerRatio: 0.48)
            p.fill(cup, start: CGPoint(x: cr.minX, y: cr.minY), end: CGPoint(x: cr.maxX, y: cr.maxY), shadow: 0.13)
            let (stem, sr) = p.pill(dx: 0.34, dy: 0.19, w: 0.135, h: 0.42)
            p.fill(stem, start: CGPoint(x: sr.minX, y: sr.minY), end: CGPoint(x: sr.maxX, y: sr.maxY), shadow: 0.11, shadowY: 0.05, rim: 0.018)
            let (bulb, br) = p.pill(dx: 0.28, dy: -0.13, w: 0.38, h: 0.30, cornerRatio: 0.48)
            p.fill(bulb, colors: p.heroColors, start: CGPoint(x: br.minX, y: br.minY), end: CGPoint(x: br.maxX, y: br.maxY), shadow: 0.13, shadowY: 0.05)
            p.dot(at: CGPoint(x: br.minX + br.width * 0.28, y: br.midY), radius: 0.045, color: spec.enamelTop.withAlphaComponent(0.72))

        case .switchGear:
            let orbit: CGFloat = 0.58
            for (s, e, bright): (CGFloat, CGFloat, Bool) in [(-.pi * 0.90, -.pi * 0.18, true), (.pi * 0.10, .pi * 0.82, false)] {
                let cols = bright ? p.heroColors : p.softColors
                p.stroke(p.arc(radius: orbit, start: s, end: e), width: 0.125, colors: cols)
                p.flatStroke(p.arc(radius: orbit, start: s + 0.12, end: e - 0.12), width: 0.022, color: UIColor.white.withAlphaComponent(u ? 0.52 : 0.14))
                let tx = -sin(e), ty = cos(e), nx = cos(e), ny = sin(e), px = nx * orbit, py = ny * orbit
                let arrow = UIBezierPath()
                arrow.move(to: p.pt(px + tx * 0.21, py + ty * 0.21))
                arrow.addLine(to: p.pt(px - tx * 0.09 + nx * 0.17, py - ty * 0.09 + ny * 0.17))
                arrow.addLine(to: p.pt(px - tx * 0.02, py - ty * 0.02))
                arrow.addLine(to: p.pt(px - tx * 0.09 - nx * 0.17, py - ty * 0.09 - ny * 0.17))
                arrow.close()
                p.fill(arrow.cgPath, colors: cols, shadow: 0.10, shadowY: 0.04, rim: 0.018)
            }
            let (orb, or) = p.pill(dx: 0, dy: 0, w: 0.44, h: 0.44)
            p.fill(orb, colors: p.heroColors, start: CGPoint(x: or.minX, y: or.minY), end: CGPoint(x: or.maxX, y: or.maxY), shadow: 0.13, shadowY: 0.05, rim: 0.022)
            p.dot(at: p.pt(-0.06, -0.07), radius: 0.038, color: UIColor.white.withAlphaComponent(u ? 0.85 : 0.25))

        case .reunion:
            let inf: (CGFloat, CGFloat) -> CGPath = { t0, t1 in
                p.sampledCurve { u0 in let t = t0 + (t1 - t0) * u0; return p.pt(0.72 * sin(t), 0.45 * sin(t * 2)) }
            }
            p.stroke(inf(-0.28, .pi + 0.28), width: 0.135, colors: p.softColors, wireAlpha: 0.36, wireWidth: 0.020)
            p.stroke(inf(.pi - 0.28, .pi * 2 + 0.28), width: 0.135, colors: p.heroColors, shadow: 0.15, shadowY: 0.06, wireAlpha: 0.62, wireWidth: 0.024)
            p.fill(p.starPath(at: p.center, points: 4, outer: 0.22, inner: 0.070), colors: u ? [.white, spec.rimAccent] : [spec.motifBright, spec.motifMid], shadow: 0.10, shadowY: 0.03, rim: nil)

        case .dial24:
            p.ring(radius: 0.74, width: 0.022, alpha: 0.18)
            for i in 0..<24 {
                let a = -.pi * 0.5 + CGFloat(i) * (.pi * 2 / 24), card = i.isMultiple(of: 6)
                let tick = CGMutablePath()
                tick.move(to: p.pt(cos(a) * (card ? 0.43 : 0.52), sin(a) * (card ? 0.43 : 0.52)))
                tick.addLine(to: p.pt(cos(a) * (card ? 0.76 : 0.72), sin(a) * (card ? 0.76 : 0.72)))
                p.stroke(tick, width: card ? 0.072 : 0.044,
                         colors: u ? (card ? p.heroColors : [spec.rimAccent, spec.motifMid]) : [spec.motifBright, spec.motifDeep],
                         shadow: card ? 0.08 : 0.04, shadowY: 0.02)
            }
            p.ring(radius: 0.34, width: 0.022, alpha: 0.36)
            let (orb, or) = p.pill(dx: 0, dy: 0, w: 0.46, h: 0.46)
            p.fill(orb, start: CGPoint(x: or.minX, y: or.minY), end: CGPoint(x: or.maxX, y: or.maxY), shadow: 0.12, shadowY: 0.05, rim: 0.022)

        case .commute:
            let h = CGMutablePath(); h.move(to: p.pt(-0.72, 0)); h.addLine(to: p.pt(0.72, 0))
            p.flatStroke(h, width: 0.024, color: UIColor.white.withAlphaComponent(u ? 0.24 : 0.10))
            let wave: (CGFloat, CGFloat) -> CGPath = { by, ph in
                p.sampledCurve(steps: 40) { t in p.pt((t - 0.5) * 1.38, by + sin(t * .pi * 2 + ph) * 0.12) }
            }
            p.stroke(wave(-0.25, -0.45), width: 0.135, colors: p.heroColors, wireAlpha: 0.60, wireWidth: 0.024)
            p.stroke(wave(0.25, .pi - 0.45), width: 0.135, colors: p.softColors, wireAlpha: 0.44, wireWidth: 0.022)
            for (ox, oy, hero): (CGFloat, CGFloat, Bool) in [(-0.52, -0.44, true), (0.52, 0.44, false)] {
                let (orb, or) = p.pill(dx: ox, dy: oy, w: 0.22, h: 0.22)
                p.fill(orb, colors: u ? (hero ? [.white, spec.motifBright] : [spec.rimAccent, spec.motifAccent]) : [spec.motifBright, spec.motifMid],
                       start: CGPoint(x: or.minX, y: or.minY), end: CGPoint(x: or.maxX, y: or.maxY), shadow: 0.09, shadowY: 0.03, rim: nil)
            }

        case .sparkle:
            let orbit: (CGFloat, CGFloat) -> CGPath = { a0, a1 in
                p.sampledCurve(steps: 36) { t in
                    let a = a0 + (a1 - a0) * t, ex = cos(a) * 0.78, ey = sin(a) * 0.28, tilt: CGFloat = -0.38
                    return p.pt(ex * cos(tilt) - ey * sin(tilt), ex * sin(tilt) + ey * cos(tilt))
                }
            }
            p.stroke(orbit(.pi * 1.02, .pi * 1.98), width: 0.068, colors: u ? [spec.motifBright, spec.motifDeep] : [spec.motifMid, spec.motifDeep], shadow: 0.08, shadowY: 0.04)
            p.fill(p.starPath(at: p.center, points: 8, outer: 0.72, inner: 0.16, mid: 0.44, startAngle: -.pi * 0.5), shadow: 0.15)
            p.flatFill(p.starPath(at: p.center, points: 4, outer: 0.28, inner: 0.09, startAngle: -.pi * 0.5), color: (u ? UIColor.white : spec.motifBright).withAlphaComponent(u ? 0.90 : 0.42))
            p.stroke(orbit(0.02, .pi - 0.02), width: 0.078, colors: p.heroColors, shadow: 0.11, wireAlpha: 0.62, wireWidth: 0.020)
            for (sx, sy, sr): (CGFloat, CGFloat, CGFloat) in [(0.54, -0.44, 0.15), (-0.56, 0.40, 0.115)] {
                p.flatFill(p.starPath(at: p.pt(sx, sy), points: 4, outer: sr, inner: sr * 0.34), color: u ? .white : spec.motifBright)
            }

        case .seasons:
            p.ring(radius: 0.56, width: 0.032, alpha: 0.24)
            for idx in 0..<4 {
                let a = CGFloat(idx) * (.pi * 0.5)
                let xf = CGAffineTransform(translationX: p.center.x, y: p.center.y).rotated(by: a)
                let petal = CGMutablePath()
                petal.move(to: CGPoint(x: 0.14 * p.r, y: 0), transform: xf)
                petal.addQuadCurve(to: CGPoint(x: 0.74 * p.r, y: 0), control: CGPoint(x: 0.44 * p.r, y: -0.26 * p.r), transform: xf)
                petal.addQuadCurve(to: CGPoint(x: 0.14 * p.r, y: 0), control: CGPoint(x: 0.44 * p.r, y: 0.26 * p.r), transform: xf)
                petal.closeSubpath()
                let cols: [UIColor] = u ? (idx.isMultiple(of: 2) ? [.white, spec.motifBright, spec.motifMid] : [spec.rimAccent, spec.motifAccent, spec.motifDeep]) : [spec.motifBright, spec.motifDeep]
                p.fill(petal, colors: cols, shadow: 0.13, shadowY: 0.05)
                let crease = CGMutablePath()
                crease.move(to: CGPoint(x: 0.24 * p.r, y: 0), transform: xf); crease.addLine(to: CGPoint(x: 0.62 * p.r, y: 0), transform: xf)
                p.flatStroke(crease, width: 0.020, color: UIColor.white.withAlphaComponent(u ? 0.52 : 0.14))
                let dA = a + .pi * 0.25
                p.flatFill(p.diamondPath(at: p.pt(cos(dA) * 0.56, sin(dA) * 0.56), radius: 0.065), color: (u ? spec.rimAccent : spec.motifBright).withAlphaComponent(u ? 0.90 : 0.40))
            }
            let (gem, gr) = p.pill(dx: 0, dy: 0, w: 0.37, h: 0.37)
            p.fill(gem, colors: p.heroColors, start: CGPoint(x: gr.minX, y: gr.minY), end: CGPoint(x: gr.maxX, y: gr.maxY), shadow: 0.12, shadowY: 0.04, rim: 0.022)

        case .rings:
            for (rad, lw, ph, bright): (CGFloat, CGFloat, CGFloat, Bool) in [(0.74, 0.072, 0.40, false), (0.56, 0.094, 1.55, true), (0.38, 0.080, 2.70, false), (0.21, 0.076, 3.85, true)] {
                let ring = CGMutablePath(), glint = CGMutablePath()
                var started = false
                for s in 0...72 {
                    let a = CGFloat(s) / 72 * .pi * 2
                    let rr = rad * (1 + 0.045 * cos(a * 3 + ph) + 0.026 * sin(a * 2 - ph))
                    let q = p.pt(cos(a) * rr, sin(a) * rr)
                    if s == 0 { ring.move(to: q) } else { ring.addLine(to: q) }
                    if a >= .pi * 1.15 && a <= .pi * 1.82 {
                        if !started { glint.move(to: q); started = true } else { glint.addLine(to: q) }
                    }
                }
                ring.closeSubpath()
                p.stroke(ring, width: lw, colors: bright ? p.heroColors : p.softColors, shadow: 0.11, shadowY: 0.04)
                p.flatStroke(glint, width: lw * 0.22, color: UIColor.white.withAlphaComponent(u ? (bright ? 0.58 : 0.36) : 0.12))
            }
            p.dot(at: p.center, radius: 0.088)
        }
    }
}

// MARK: - Offscreen 3D PBR Thumbnail Cache (Pooled Metal Renderers + Non-Blocking Disk Cache)

final class Medal3DThumbnailCache: @unchecked Sendable {
    static let shared = Medal3DThumbnailCache()

    private final class RendererSlot {
        let renderer: SCNRenderer
        let scene: SCNScene
        let holder = SCNNode()
        init(device: MTLDevice?) {
            scene = Medal3DSceneFactory.makeLightingScene()
            scene.rootNode.addChildNode(holder)
            renderer = SCNRenderer(device: device, options: nil)
            renderer.scene = scene
            renderer.autoenablesDefaultLighting = false
        }
        func snapshot(milestone: ListeningMilestone, pixels: Int) -> UIImage {
            let texPx: CGFloat = pixels <= 360 ? 320 : 768
            let node = Medal3DSceneFactory.makeMedalNode(for: milestone, frontOnly: true, texturePixels: texPx)
            node.eulerAngles = SCNVector3(0, 0, 0)
            holder.addChildNode(node)
            let aa: SCNAntialiasingMode = pixels <= 360 ? .multisampling2X : .multisampling4X
            let img = renderer.snapshot(atTime: 0, with: CGSize(width: pixels, height: pixels), antialiasingMode: aa)
            node.removeFromParentNode()
            return img
        }
    }

    private let cache = NSCache<NSString, UIImage>()
    private let renderQueue = DispatchQueue(label: "app.fawen.resonance.medal3d.cache", qos: .userInitiated, attributes: .concurrent)
    private let diskQueue = DispatchQueue(label: "app.fawen.resonance.medal3d.disk", qos: .utility)
    private let metalDevice = MTLCreateSystemDefaultDevice()
    private let poolLock = NSLock()
    private var pool: [RendererSlot] = []
    private var knownDiskFiles = Set<String>()
    private let diskDir: URL?

    private init() {
        cache.countLimit = 96
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("MedalThumbs-v4", isDirectory: true)
        if let dir {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            if let files = try? FileManager.default.contentsOfDirectory(atPath: dir.path) {
                knownDiskFiles = Set(files)
            }
        }
        diskDir = dir
    }

    private func keyString(for m: ListeningMilestone, pixels: Int) -> String {
        let prog = m.unlocked ? 100 : Int((m.progress * 100).rounded())
        let unit = m.badgeUnit.replacingOccurrences(of: "/", with: "_")
        return "\(m.id)-\(m.unlocked ? 1 : 0)-\(prog)-\(unit)-\(pixels)"
    }

    private func checkoutSlot() -> RendererSlot {
        poolLock.lock()
        let slot = pool.isEmpty ? nil : pool.removeLast()
        poolLock.unlock()
        return slot ?? RendererSlot(device: metalDevice)
    }

    private func returnSlot(_ slot: RendererSlot) {
        poolLock.lock()
        if pool.count < 4 { pool.append(slot) }
        poolLock.unlock()
    }

    func cachedImage(for m: ListeningMilestone, pixels: Int = 288) -> UIImage? {
        let ks = keyString(for: m, pixels: pixels), k = ks as NSString
        if let hit = cache.object(forKey: k) { return hit }
        let file = "\(ks).png"
        poolLock.lock(); let exists = knownDiskFiles.contains(file); poolLock.unlock()
        guard exists, let url = diskDir?.appendingPathComponent(file),
              let data = try? Data(contentsOf: url), let img = UIImage(data: data) else { return nil }
        cache.setObject(img, forKey: k)
        return img
    }

    func loadImage(for m: ListeningMilestone, pixels: Int = 288) async -> UIImage {
        if let hit = cachedImage(for: m, pixels: pixels) { return hit }
        let ks = keyString(for: m, pixels: pixels), k = ks as NSString, file = "\(ks).png"
        return await withCheckedContinuation { cont in
            renderQueue.async {
                if let hit = self.cachedImage(for: m, pixels: pixels) { cont.resume(returning: hit); return }
                let slot = self.checkoutSlot()
                let img = slot.snapshot(milestone: m, pixels: pixels)
                self.returnSlot(slot)
                self.cache.setObject(img, forKey: k)
                cont.resume(returning: img)
                // Non-blocking background disk persistence (zero PNG compression stall on render path)
                if let url = self.diskDir?.appendingPathComponent(file) {
                    self.diskQueue.async {
                        if let data = img.pngData(), (try? data.write(to: url, options: .atomic)) != nil {
                            self.poolLock.lock(); self.knownDiskFiles.insert(file); self.poolLock.unlock()
                        }
                    }
                }
            }
        }
    }

    func prewarm(_ items: [ListeningMilestone], pixels: Int = 288) async {
        let missing = items.filter { cachedImage(for: $0, pixels: pixels) == nil }
        guard !missing.isEmpty else { return }
        await withTaskGroup(of: Void.self) { group in
            var idx = 0
            let limit = min(4, missing.count)
            while idx < limit {
                let item = missing[idx]; idx += 1
                group.addTask { _ = await self.loadImage(for: item, pixels: pixels) }
            }
            while await group.next() != nil {
                if Task.isCancelled { break }
                if idx < missing.count {
                    let item = missing[idx]; idx += 1
                    group.addTask { _ = await self.loadImage(for: item, pixels: pixels) }
                }
            }
        }
    }
}

// MARK: - 3D Rendered Thumbnail & Interactive SceneKit Medal View

struct AnodizedMedalThumbnail: View {
    let milestone: ListeningMilestone
    var size: CGFloat = 86

    @State private var rendered: UIImage?
    @Environment(\.colorScheme) private var scheme

    private var cacheKey: String { "\(milestone.id)-\(milestone.unlocked)-\(Int((milestone.progress * 100).rounded()))" }

    var body: some View {
        ZStack {
            Ellipse()
                .fill(Color.black.opacity(scheme == .dark ? 0.58 : (milestone.unlocked ? 0.22 : 0.14)))
                .frame(width: size * 0.62, height: max(6, size * 0.11))
                .blur(radius: max(3.5, size * 0.055))
                .offset(y: size * 0.45)

            if let image = rendered ?? Medal3DThumbnailCache.shared.cachedImage(for: milestone) {
                Image(uiImage: image).resizable().interpolation(.high).scaledToFit().frame(width: size, height: size)
            } else {
                Circle().fill(Palette.innerWell).frame(width: size * 0.78, height: size * 0.78)
            }
        }
        .frame(width: size, height: size + 8)
        .task(id: cacheKey) {
            if let hit = Medal3DThumbnailCache.shared.cachedImage(for: milestone) { rendered = hit; return }
            let img = await Medal3DThumbnailCache.shared.loadImage(for: milestone)
            if !Task.isCancelled { rendered = img }
        }
        .accessibilityHidden(true)
    }
}

private struct InteractiveSceneKitMedalView: UIViewRepresentable {
    let milestone: ListeningMilestone
    let reduceMotion: Bool

    func makeCoordinator() -> Coordinator { Coordinator(reduceMotion: reduceMotion) }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView(frame: .zero)
        view.backgroundColor = .clear; view.isOpaque = false
        view.antialiasingMode = .multisampling4X
        view.allowsCameraControl = false; view.autoenablesDefaultLighting = false
        view.preferredFramesPerSecond = 120; view.rendersContinuously = false
        let (scene, node) = Medal3DSceneFactory.makeScene(for: milestone)
        view.scene = scene
        view.addGestureRecognizer(UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePan(_:))))
        context.coordinator.attach(view: view, medalNode: node, milestoneID: milestone.id)
        return view
    }

    func updateUIView(_ uiView: SCNView, context: Context) {
        context.coordinator.reduceMotion = reduceMotion
        if context.coordinator.milestoneID != milestone.id {
            let (scene, node) = Medal3DSceneFactory.makeScene(for: milestone)
            uiView.scene = scene
            context.coordinator.attach(view: uiView, medalNode: node, milestoneID: milestone.id)
        }
    }

    static func dismantleUIView(_ uiView: SCNView, coordinator: Coordinator) { coordinator.stopDisplayLink() }

    @MainActor
    final class Coordinator: NSObject {
        var reduceMotion: Bool, milestoneID = ""
        private weak var scnView: SCNView?
        private weak var medalNode: SCNNode?
        private var displayLink: CADisplayLink?
        private var rotY: Float = 0, rotX: Float = 0, velY: Float = 0, revealProgress: Float = 1
        private var wasBack = false, revealMidHapticFired = false
        private var lastTimestamp: CFTimeInterval = 0
        private let revealStartY: Float = -.pi * 1.12, revealStartX: Float = 0.18

        init(reduceMotion: Bool) { self.reduceMotion = reduceMotion }

        func attach(view: SCNView, medalNode: SCNNode, milestoneID: String) {
            (scnView, self.medalNode, self.milestoneID, velY) = (view, medalNode, milestoneID, 0)
            stopDisplayLink()
            if reduceMotion {
                (rotY, rotX, revealProgress, wasBack) = (0, 0, 1, false)
                medalNode.eulerAngles = SCNVector3(0, 0, 0); medalNode.scale = SCNVector3(1, 1, 1)
                return
            }
            (rotY, rotX, wasBack, revealProgress, revealMidHapticFired) = (revealStartY, revealStartX, true, 0, false)
            medalNode.eulerAngles = SCNVector3(rotX, rotY, 0); medalNode.scale = SCNVector3(0.84, 0.84, 0.84)
            startDisplayLink()
        }

        func stopDisplayLink() { displayLink?.invalidate(); displayLink = nil }

        private func startDisplayLink() {
            guard displayLink == nil else { return }
            lastTimestamp = CACurrentMediaTime()
            let link = CADisplayLink(target: self, selector: #selector(step(_:)))
            link.add(to: .main, forMode: .common)
            displayLink = link
        }

        @objc func handlePan(_ g: UIPanGestureRecognizer) {
            guard let view = scnView, let node = medalNode else { return }
            switch g.state {
            case .began:
                revealProgress = 1; velY = 0; node.scale = SCNVector3(1, 1, 1); stopDisplayLink()
            case .changed:
                let d = g.translation(in: view); g.setTranslation(.zero, in: view)
                rotY += Float(d.x) * 0.015
                rotX = max(-0.52, min(0.52, rotX + Float(d.y) * 0.010))
                velY = Float(d.x) * 0.014
                applyPose(); checkFlipHaptic()
            case .ended, .cancelled, .failed:
                let vx = g.velocity(in: view).x
                if abs(vx) > 40 { velY = max(-0.26, min(0.26, Float(vx) * 0.00018)) }
                if abs(velY) > 0.0015 || abs(rotX) > 0.01 { startDisplayLink() }
            default: break
            }
        }

        @objc private func step(_ link: CADisplayLink) {
            guard let node = medalNode else { stopDisplayLink(); return }
            let dt = Float(min(0.05, max(0.002, link.timestamp - lastTimestamp)))
            lastTimestamp = link.timestamp

            if revealProgress < 1 {
                revealProgress = min(1, revealProgress + dt / 1.05)
                let t = revealProgress, eased = 1 - pow(1 - t, 4)
                rotY = revealStartY * (1 - eased) + sin(t * .pi) * (1 - t) * 0.09
                rotX = revealStartX * (1 - eased)
                let sc: Float = 0.84 + 0.16 * eased
                node.scale = SCNVector3(sc, sc, sc); applyPose()
                if !revealMidHapticFired && cos(rotY) >= 0 { revealMidHapticFired = true; wasBack = false; TactileEngine.shared.faderDetent() }
                if revealProgress >= 1 {
                    (rotY, rotX) = (0, 0); node.scale = SCNVector3(1, 1, 1); applyPose()
                    TactileEngine.shared.lockConfirm(); stopDisplayLink()
                }
                return
            }
            let frames = dt * 60
            rotY += velY * frames; velY *= pow(0.945, frames); rotX *= pow(0.92, frames)
            applyPose(); checkFlipHaptic()
            if abs(velY) <= 0.0012 && abs(rotX) <= 0.004 { (velY, rotX) = (0, 0); applyPose(); stopDisplayLink() }
        }

        private func applyPose() { medalNode?.eulerAngles = SCNVector3(rotX, rotY, 0) }
        private func checkFlipHaptic() {
            let back = cos(rotY) < 0
            if back != wasBack { wasBack = back; TactileEngine.shared.faderDetent() }
        }
    }
}

// MARK: - Listening Overview Entry Card

struct MilestonesOverviewCard: View {
    let snapshot: ListeningMilestonesSnapshot
    let zoomNamespace: Namespace.ID
    let onOpen: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    private var previewItems: [ListeningMilestone] { Array((snapshot.unlocked + snapshot.locked).prefix(4)) }

    var body: some View {
        Button { TactileEngine.shared.faderDetent(); onOpen() } label: {
            SculptedBentoCard(padding: 18, cornerRadius: 26, spacing: 14) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(L10n.tr("milestones.title")).font(.headline.weight(.semibold)).tracking(-0.2).foregroundStyle(.primary)
                    Spacer(minLength: 8)
                    Text("\(snapshot.unlockedCount) / \(snapshot.totalCount)")
                        .font(.subheadline.weight(.semibold)).fontDesign(.rounded).monospacedDigit().foregroundStyle(Palette.muted)
                    Image(systemName: "chevron.forward").font(.caption.weight(.semibold)).foregroundStyle(Palette.muted).flipsForRightToLeftLayoutDirection(true)
                }
                if !previewItems.isEmpty {
                    HStack(spacing: 0) {
                        ForEach(previewItems) { item in
                            VStack(spacing: 5) {
                                AnodizedMedalThumbnail(milestone: item, size: typeSize.isAccessibilitySize ? 62 : 74)
                                Text(L10n.tr(item.titleKey)).font(.caption2.weight(.medium))
                                    .foregroundStyle(item.unlocked ? .primary : Palette.muted).lineLimit(1).minimumScaleFactor(0.78)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .matchedTransitionSource(id: "milestones-card", in: zoomNamespace)
        }
        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.98))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("listening-milestones-card")
    }
}

// MARK: - Full Milestones Gallery Stage

struct MilestonesStudioStage: View {
    let snapshot: ListeningMilestonesSnapshot
    let onBack: () -> Void

    @State private var selectedCategory: MilestoneCategory?
    @State private var inspected: ListeningMilestone?
    @State private var scrollState = StudioHeaderScrollState()
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.appThemeColor) private var themeColor

    private func filtered(_ list: [ListeningMilestone]) -> [ListeningMilestone] {
        guard let selectedCategory else { return list }
        return list.filter { $0.category == selectedCategory }
    }

    var body: some View {
        let _ = themeColor
        let cols = Array(repeating: GridItem(.flexible(), spacing: 10), count: typeSize.isAccessibilitySize ? 2 : 3)
        let unlocked = filtered(snapshot.unlocked), locked = filtered(snapshot.locked)

        ZStack {
            StudioAtmosphereBackdrop(spotlightKind: nil)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    categoryFilterStrip
                    ForEach([(L10n.tr("milestones.section.unlocked"), unlocked), (L10n.tr("milestones.section.locked"), locked)], id: \.0) { title, items in
                        if !items.isEmpty {
                            HStack(alignment: .firstTextBaseline) {
                                Text(title).font(.headline.weight(.bold)).tracking(-0.2).accessibilityAddTraits(.isHeader)
                                Spacer()
                                Text("\(items.count)").font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(Palette.muted)
                            }
                            .padding(.horizontal, 2)
                            LazyVGrid(columns: cols, spacing: 22) { ForEach(items, content: medalGridButton) }
                        }
                    }
                }
                .padding(.horizontal, 18).padding(.top, 6).padding(.bottom, 40)
                .frame(maxWidth: 720).frame(maxWidth: .infinity)
            }
            .environment(\.updateStudioHeaderScroll) { scrollState.applyQuantizedStep($0) }
            .trackStudioScrollHeader()
            .adaptiveTopSafeAreaBar(scrollState: scrollState) {
                ZStack {
                    Text(L10n.tr("milestones.title")).font(.headline.weight(.semibold)).tracking(-0.2).foregroundStyle(.primary).lineLimit(1)
                    HStack {
                        Button { TactileEngine.shared.faderDetent(); onBack() } label: {
                            Image(systemName: "chevron.backward").font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                                .frame(width: 40, height: 40).adaptiveGlassSurface(in: .circle, interactive: true)
                                .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.93))
                        .accessibilityLabel(L10n.tr("common.back")).accessibilityIdentifier("milestones-back")
                        Spacer()
                        Text("\(snapshot.unlockedCount) / \(snapshot.totalCount)")
                            .font(.subheadline.weight(.semibold)).fontDesign(.rounded).monospacedDigit()
                            .foregroundStyle(Palette.muted)
                            .padding(.trailing, 4)
                    }
                }
                .padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 6)
            } fallbackFill: { StudioHeaderScrollFill(state: scrollState) }
        }
        .fullScreenCover(item: $inspected) { MilestoneInspectShowcaseView(milestone: $0).environment(\.appThemeColor, themeColor) }
        .task(id: snapshot.totalCount) { await Medal3DThumbnailCache.shared.prewarm(snapshot.items) }
    }

    private var categoryFilterStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                categoryChip(title: L10n.tr("common.all"), selected: selectedCategory == nil) { selectedCategory = nil }
                ForEach(MilestoneCategory.allCases) { cat in
                    categoryChip(title: L10n.tr(cat.titleKey), selected: selectedCategory == cat) { selectedCategory = cat }
                }
            }
            .padding(.horizontal, 1)
        }
    }

    private func categoryChip(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            TactileEngine.shared.faderDetent()
            withAnimation(reduceMotion ? nil : .snappy(duration: 0.22)) { action() }
        } label: {
            Text(title).font(.caption.weight(.semibold))
                .foregroundStyle(selected ? themeColor.onAccentInk(scheme: scheme) : Palette.muted)
                .padding(.horizontal, 14).padding(.vertical, 7)
                .background(selected ? Palette.accent : Palette.surface, in: Capsule())
                .overlay { if !selected { Capsule().strokeBorder(Palette.hairline, lineWidth: 0.6) } }
        }
        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.95))
    }

    private func medalGridButton(_ item: ListeningMilestone) -> some View {
        Button { TactileEngine.shared.faderDetent(); inspected = item } label: {
            VStack(spacing: 6) {
                AnodizedMedalThumbnail(milestone: item, size: 102)
                Text(L10n.tr(item.titleKey)).font(.caption.weight(.semibold))
                    .foregroundStyle(item.unlocked ? .primary : Palette.muted).lineLimit(1).minimumScaleFactor(0.82)
                Text(item.achievedDate.map(L10n.dateYMD) ?? "\(Int((item.progress * 100).rounded()))%")
                    .font(.caption2).monospacedDigit().foregroundStyle(Palette.subtleInk).lineLimit(1)
            }
            .frame(maxWidth: .infinity).contentShape(Rectangle())
        }
        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.95))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("milestone-item-\(item.id)")
    }
}

// MARK: - 3D Inspect Showcase + Native Commemorative Share Sheet

private struct MilestoneInspectShowcaseView: View {
    let milestone: ListeningMilestone

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.appThemeColor) private var themeColor
    @State private var exportImage: UIImage?

    private var inspectMetaLine: String {
        if milestone.unlocked {
            return milestone.achievedDate.map { "\(L10n.dateYMD($0)) · \(milestone.currentMetric)" } ?? milestone.currentMetric
        }
        let pct = Int((milestone.progress * 100).rounded())
        return milestone.remainingMetric.map { "\(pct)% · \(milestone.currentMetric) / \($0)" } ?? "\(pct)% · \(milestone.currentMetric)"
    }

    var body: some View {
        let spec = MedalPBRMaterialSpec.resolve(milestone.metal, unlocked: milestone.unlocked)
        ZStack {
            (scheme == .dark ? Color(red: 0.02, green: 0.024, blue: 0.034) : Palette.canvas).ignoresSafeArea()
            RadialGradient(colors: [spec.glowHex.opacity(scheme == .dark ? 0.17 : 0.11), .clear],
                           center: UnitPoint(x: 0.5, y: 0.34), startRadius: 16, endRadius: 290).ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button { TactileEngine.shared.faderDetent(); dismiss() } label: {
                        Image(systemName: "xmark").font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                            .frame(width: 38, height: 38).adaptiveGlassSurface(in: .circle, interactive: true)
                            .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.92))
                    .accessibilityLabel(L10n.tr("common.done")).accessibilityIdentifier("milestone-inspect-close")
                }
                .padding(.horizontal, 18).padding(.top, 10)

                Spacer(minLength: 6)

                ZStack {
                    Ellipse().fill(Color.black.opacity(scheme == .dark ? 0.55 : 0.18))
                        .frame(width: 196, height: 24).blur(radius: 14).offset(y: 152)
                    InteractiveSceneKitMedalView(milestone: milestone, reduceMotion: reduceMotion).frame(width: 344, height: 344)
                }

                Spacer(minLength: 14)

                VStack(spacing: 18) {
                    VStack(spacing: 8) {
                        Text(L10n.tr(milestone.titleKey)).font(.system(size: 26, weight: .bold, design: .rounded)).tracking(-0.4).multilineTextAlignment(.center)
                        Text(L10n.tr(milestone.descKey)).font(.subheadline).foregroundStyle(Palette.muted).multilineTextAlignment(.center).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                        Text(inspectMetaLine).font(.footnote.weight(.medium)).monospacedDigit().foregroundStyle(Palette.subtleInk).multilineTextAlignment(.center).padding(.top, 2)
                        if !milestone.unlocked {
                            AcousticProgressBar(fraction: milestone.progress, color: spec.glowHex, height: 4).frame(width: 164).padding(.top, 4)
                        }
                    }
                    .padding(.horizontal, 12)

                    actionBar.padding(.top, 6)
                }
                .padding(.horizontal, 26).padding(.bottom, 28).frame(maxWidth: 420)
            }
        }
        .task(id: milestone.id) { if milestone.unlocked { await prepareSharePoster() } }
    }

    @ViewBuilder private var actionBar: some View {
        let shareTitle = "\(L10n.tr(milestone.titleKey)) · \(L10n.tr("app.title"))"
        if milestone.unlocked, let ready = exportImage {
            let shared = Image(uiImage: ready)
            ShareLink(item: shared, preview: SharePreview(shareTitle, image: shared)) {
                Label(L10n.tr("milestones.share"), systemImage: "square.and.arrow.up")
                    .font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).padding(.vertical, 13)
            }
            .adaptiveGlassButtonStyle(prominent: true).tint(themeColor.accent).buttonBorderShape(.capsule)
            .accessibilityIdentifier("milestone-share-button")
        } else if milestone.unlocked {
            Button {} label: { ProgressView().frame(maxWidth: .infinity).padding(.vertical, 13) }
                .adaptiveGlassButtonStyle(prominent: true).tint(themeColor.accent).buttonBorderShape(.capsule).disabled(true)
        } else {
            Button { TactileEngine.shared.faderDetent(); dismiss() } label: {
                Text(L10n.tr("common.done")).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).padding(.vertical, 13)
            }
            .adaptiveGlassButtonStyle(prominent: true).tint(themeColor.accent).buttonBorderShape(.capsule)
        }
    }

    @MainActor private func prepareSharePoster() async {
        let snap = await Medal3DThumbnailCache.shared.loadImage(for: milestone, pixels: 768)
        guard !Task.isCancelled else { return }
        let icon = AppIconOption.from(alternateIconName: UIApplication.shared.alternateIconName).previewAssetName
        let poster = MilestoneSharePosterView(milestone: milestone, medalImage: snap, iconAssetName: icon)
            .environment(\.colorScheme, .dark).environment(\.calendar, calendar).environment(\.locale, locale)
            .environment(\.layoutDirection, layoutDirection).environment(\.dynamicTypeSize, .large)
        let r = ImageRenderer(content: poster); r.scale = 3; r.isOpaque = true
        exportImage = r.cgImage.map { UIImage(cgImage: $0, scale: 3, orientation: .up) } ?? r.uiImage
    }
}

private struct MilestoneSharePosterView: View {
    let milestone: ListeningMilestone
    let medalImage: UIImage
    let iconAssetName: String

    var body: some View {
        let spec = MedalPBRMaterialSpec.resolve(milestone.metal, unlocked: true)
        let meta = milestone.achievedDate.map { "\(L10n.dateYMD($0)) · \(milestone.currentMetric)" } ?? milestone.currentMetric
        ZStack {
            LinearGradient(colors: [Color(red: 0.048, green: 0.058, blue: 0.088), Color(red: 0.022, green: 0.026, blue: 0.040), Color(red: 0.012, green: 0.014, blue: 0.022)],
                           startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [spec.glowHex.opacity(0.24), .clear], center: UnitPoint(x: 0.5, y: 0.34), startRadius: 12, endRadius: 215)

            VStack(spacing: 0) {
                Spacer(minLength: 26)
                ZStack {
                    Ellipse().fill(Color.black.opacity(0.56)).frame(width: 178, height: 22).blur(radius: 14).offset(y: 124)
                    Image(uiImage: medalImage).resizable().interpolation(.high).scaledToFit().frame(width: 264, height: 264)
                }
                Spacer(minLength: 24)
                VStack(spacing: 8) {
                    Text(L10n.tr(milestone.titleKey)).font(.system(size: 27, weight: .bold, design: .rounded)).tracking(-0.4).foregroundStyle(.white).multilineTextAlignment(.center)
                    Text(L10n.tr(milestone.descKey)).font(.system(size: 14)).foregroundStyle(Color.white.opacity(0.66)).multilineTextAlignment(.center).lineSpacing(2)
                    Text(meta).font(.system(size: 13, weight: .medium)).monospacedDigit().foregroundStyle(Color.white.opacity(0.42)).padding(.top, 2)
                }
                .padding(.horizontal, 28)
                Spacer(minLength: 28)
                HStack(spacing: 7) {
                    AppIconSquircle(assetName: iconAssetName, size: 18, cornerRadius: 4.5, showBorder: false)
                    Text(L10n.tr("app.title")).font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.white.opacity(0.54))
                }
                .padding(.bottom, 24)
            }
        }
        .frame(width: 360, height: 500)
    }
}
