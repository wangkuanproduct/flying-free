#!/usr/bin/env swift
// Compile Flying Free's supplied artwork for Finder, SwiftUI and the menu bar.
// Usage: swift app/scripts/make_icon.swift [output.icns]
import AppKit
import CoreGraphics
import Foundation
import ImageIO

let resources = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .deletingLastPathComponent().appendingPathComponent("Resources")
let outPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : resources.appendingPathComponent("AppIcon.icns").path
let output = URL(fileURLWithPath: outPath).deletingLastPathComponent()
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
let source = resources.appendingPathComponent("FlyingFree.png")
guard let file = CGImageSourceCreateWithURL(source as CFURL, nil),
      let artwork = CGImageSourceCreateImageAtIndex(file, 0, nil) else {
    fatalError("Cannot read \(source.path)")
}

func canvas(_ px: Int) -> CGContext {
    let context = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8,
                            bytesPerRow: px * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.interpolationQuality = .high
    return context
}

// The white margin is 12.6% on each side of the original artwork. Keep a small
// transparent inset and only key the outer matte, preserving the white plane.
func writeMarks() throws {
    let px = 512
    let color = canvas(px), template = canvas(px)
    color.draw(artwork, in: CGRect(x: -76, y: -76, width: 664, height: 664))
    let rgba = color.data!.assumingMemoryBound(to: UInt8.self)
    let mono = template.data!.assumingMemoryBound(to: UInt8.self)
    for y in 0..<px {
        for x in 0..<px {
            let i = (y * px + x) * 4
            let dx = x - px / 2, dy = y - px / 2
            let outer = dx * dx + dy * dy > 162 * 162
            let red = Int(rgba[i])
            let alpha = outer ? min(255, max(0, 247 - red) * 3) : 255
            // Remove the contribution of the white matte from premultiplied RGB.
            for c in i..<(i + 3) {
                rgba[c] = UInt8(max(0, Int(rgba[c]) - (255 - alpha)))
            }
            rgba[i + 3] = UInt8(alpha)
            mono[i + 3] = UInt8(alpha)
        }
    }
    // At menu-bar sizes the plane needs a solid cutout without its 3D shading.
    // Trace the plane's contour in the original 480-unit design space.
    template.saveGState()
    template.translateBy(x: -76, y: 588)
    template.scaleBy(x: 664.0 / 480, y: -664.0 / 480)
    template.setBlendMode(.clear)
    template.move(to: CGPoint(x: 161, y: 216))
    template.addLine(to: CGPoint(x: 302, y: 160))
    template.addCurve(to: CGPoint(x: 324, y: 182), control1: CGPoint(x: 319, y: 153), control2: CGPoint(x: 331, y: 165))
    template.addLine(to: CGPoint(x: 274, y: 315))
    template.addCurve(to: CGPoint(x: 241, y: 316), control1: CGPoint(x: 268, y: 331), control2: CGPoint(x: 248, y: 331))
    template.addLine(to: CGPoint(x: 219, y: 268))
    template.addLine(to: CGPoint(x: 160, y: 248))
    template.addCurve(to: CGPoint(x: 161, y: 216), control1: CGPoint(x: 145, y: 243), control2: CGPoint(x: 145, y: 222))
    template.closePath()
    template.fillPath()
    template.restoreGState()
    for (name, context) in [("BrandMark.png", color), ("BrandTemplate.png", template)] {
        let image = NSBitmapImageRep(cgImage: context.makeImage()!)
        try image.representation(using: .png, properties: [:])!.write(to: output.appendingPathComponent(name))
    }
}

func drawIcon(size px: Int) -> NSBitmapImageRep {
    let context = canvas(px)
    let s = CGFloat(px)
    let frame = CGRect(x: 0, y: 0, width: s, height: s).insetBy(dx: s * 0.095, dy: s * 0.095)
    let path = CGPath(roundedRect: frame, cornerWidth: s * 0.18, cornerHeight: s * 0.18, transform: nil)
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -s * 0.018), blur: s * 0.025, color: CGColor(gray: 0, alpha: 0.19))
    context.setFillColor(CGColor(gray: 1, alpha: 1))
    context.addPath(path)
    context.fillPath()
    context.restoreGState()
    context.addPath(path)
    context.clip()
    context.draw(artwork, in: frame.insetBy(dx: -s * 0.04, dy: -s * 0.04))
    return NSBitmapImageRep(cgImage: context.makeImage()!)
}

try writeMarks()
let fm = FileManager.default
let tmpDir = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("FlyingFree-\(ProcessInfo.processInfo.processIdentifier).iconset")
try? fm.removeItem(at: tmpDir)
try fm.createDirectory(at: tmpDir, withIntermediateDirectories: true)

// iconset names: icon_<pt>x<pt>.png and the 2x variant with an "@2x" suffix.
let specs: [(String, Int)] = [16, 32, 128, 256, 512].flatMap { pt in
    [1, 2].map { scale in ("icon_\(pt)x\(pt)\(scale == 2 ? "@" + "2x" : "").png", pt * scale) }
}

for (name, px) in specs {
    let rep = drawIcon(size: px)
    let data = rep.representation(using: .png, properties: [:])!
    try data.write(to: tmpDir.appendingPathComponent(name))
}

let outURL = URL(fileURLWithPath: outPath)
try fm.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)

let proc = Process()
proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
proc.arguments = ["-c", "icns", tmpDir.path, "-o", outURL.path]
try proc.run()
proc.waitUntilExit()
guard proc.terminationStatus == 0 else {
    fputs("iconutil failed with status \(proc.terminationStatus)\n", stderr)
    exit(1)
}

// Keep a 512px preview copy only if FLYINGFREE_ICON_PREVIEW is set.
if let preview = ProcessInfo.processInfo.environment["FLYINGFREE_ICON_PREVIEW"], !preview.isEmpty {
    try? fm.removeItem(atPath: preview)
    try fm.copyItem(at: tmpDir.appendingPathComponent("icon_512x512.png"), to: URL(fileURLWithPath: preview))
}

try? fm.removeItem(at: tmpDir)
print("wrote \(outURL.path)")
