#!/usr/bin/env swift
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: generate-icon.swift <output.icns>\n", stderr)
    exit(1)
}

let outputURL = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: outputURL.deletingLastPathComponent(), withIntermediateDirectories: true)

func renderIcon(pixelSize: Int) -> Data {
    let size = CGFloat(pixelSize)
    let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
    let ctx = CGContext(
        data: nil,
        width: pixelSize,
        height: pixelSize,
        bitsPerComponent: 8,
        bytesPerRow: pixelSize * 4,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    // macOS Big Sur / Ventura / Sequoia / Tahoe optical icon inset (~10%)
    let inset = size * 0.095
    let cardRect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
    let cornerRadius = cardRect.width * 0.225

    let outerPath = CGPath(roundedRect: cardRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    // Outer ambient shadow
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -size * 0.018), blur: size * 0.045, color: CGColor(gray: 0, alpha: 0.28))
    ctx.addPath(outerPath)
    ctx.setFillColor(CGColor(red: 0.16, green: 0.36, blue: 0.94, alpha: 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    // Gradient sky-to-indigo background inside squircle
    ctx.saveGState()
    ctx.addPath(outerPath)
    ctx.clip()

    let bgColors = [
        CGColor(red: 0.20, green: 0.56, blue: 0.99, alpha: 1.0),
        CGColor(red: 0.24, green: 0.33, blue: 0.91, alpha: 1.0),
        CGColor(red: 0.15, green: 0.20, blue: 0.58, alpha: 1.0)
    ] as CFArray
    let bgGradient = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 0.55, 1.0])!
    ctx.drawLinearGradient(
        bgGradient,
        start: CGPoint(x: cardRect.minX, y: cardRect.maxY),
        end: CGPoint(x: cardRect.maxX, y: cardRect.minY),
        options: []
    )

    // Subtle top specular glow
    let glowColors = [
        CGColor(red: 1, green: 1, blue: 1, alpha: 0.30),
        CGColor(red: 1, green: 1, blue: 1, alpha: 0.0)
    ] as CFArray
    let glowGradient = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 1.0])!
    ctx.drawRadialGradient(
        glowGradient,
        startCenter: CGPoint(x: cardRect.midX, y: cardRect.maxY * 0.96),
        startRadius: 0,
        endCenter: CGPoint(x: cardRect.midX, y: cardRect.maxY * 0.88),
        endRadius: cardRect.width * 0.65,
        options: []
    )

    // Back frosted card layer (represents clipboard stack)
    let backCardRect = CGRect(
        x: cardRect.minX + cardRect.width * 0.23,
        y: cardRect.minY + cardRect.height * 0.19,
        width: cardRect.width * 0.54,
        height: cardRect.height * 0.58
    )
    ctx.saveGState()
    ctx.translateBy(x: backCardRect.midX, y: backCardRect.midY)
    ctx.rotate(by: -0.09)
    ctx.translateBy(x: -backCardRect.midX, y: -backCardRect.midY)
    let backPath = CGPath(roundedRect: backCardRect, cornerWidth: size * 0.07, cornerHeight: size * 0.07, transform: nil)
    ctx.addPath(backPath)
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.32))
    ctx.fillPath()
    ctx.restoreGState()

    // Front crisp white glass card
    let frontCardRect = CGRect(
        x: cardRect.minX + cardRect.width * 0.24,
        y: cardRect.minY + cardRect.height * 0.17,
        width: cardRect.width * 0.52,
        height: cardRect.height * 0.57
    )
    let frontPath = CGPath(roundedRect: frontCardRect, cornerWidth: size * 0.075, cornerHeight: size * 0.075, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -size * 0.015), blur: size * 0.04, color: CGColor(gray: 0, alpha: 0.22))
    ctx.addPath(frontPath)
    ctx.setFillColor(CGColor(red: 0.98, green: 0.99, blue: 1.0, alpha: 0.96))
    ctx.fillPath()
    ctx.restoreGState()

    // Top clipboard clasp pill
    let claspWidth = frontCardRect.width * 0.44
    let claspHeight = frontCardRect.height * 0.145
    let claspRect = CGRect(
        x: frontCardRect.midX - claspWidth / 2,
        y: frontCardRect.maxY - claspHeight * 0.48,
        width: claspWidth,
        height: claspHeight
    )
    let claspPath = CGPath(roundedRect: claspRect, cornerWidth: claspHeight / 2, cornerHeight: claspHeight / 2, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -size * 0.006), blur: size * 0.016, color: CGColor(gray: 0, alpha: 0.2))
    ctx.addPath(claspPath)
    ctx.setFillColor(CGColor(red: 0.88, green: 0.93, blue: 1.0, alpha: 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    // Inner thumbnail + text lines inside the front card
    let contentInsetX = frontCardRect.width * 0.14
    let thumbRect = CGRect(
        x: frontCardRect.minX + contentInsetX,
        y: frontCardRect.minY + frontCardRect.height * 0.44,
        width: frontCardRect.width - contentInsetX * 2,
        height: frontCardRect.height * 0.28
    )
    let thumbPath = CGPath(roundedRect: thumbRect, cornerWidth: size * 0.03, cornerHeight: size * 0.03, transform: nil)
    ctx.saveGState()
    ctx.addPath(thumbPath)
    ctx.clip()
    let thumbColors = [
        CGColor(red: 0.34, green: 0.68, blue: 1.0, alpha: 0.85),
        CGColor(red: 0.44, green: 0.42, blue: 0.96, alpha: 0.9)
    ] as CFArray
    let thumbGradient = CGGradient(colorsSpace: colorSpace, colors: thumbColors, locations: [0.0, 1.0])!
    ctx.drawLinearGradient(
        thumbGradient,
        start: CGPoint(x: thumbRect.minX, y: thumbRect.maxY),
        end: CGPoint(x: thumbRect.maxX, y: thumbRect.minY),
        options: []
    )
    ctx.restoreGState()

    // Text line bars
    let barHeight = max(1.0, frontCardRect.height * 0.058)
    let bar1 = CGRect(
        x: frontCardRect.minX + contentInsetX,
        y: frontCardRect.minY + frontCardRect.height * 0.28,
        width: frontCardRect.width - contentInsetX * 2,
        height: barHeight
    )
    let bar2 = CGRect(
        x: frontCardRect.minX + contentInsetX,
        y: frontCardRect.minY + frontCardRect.height * 0.16,
        width: (frontCardRect.width - contentInsetX * 2) * 0.68,
        height: barHeight
    )
    ctx.setFillColor(CGColor(red: 0.22, green: 0.33, blue: 0.68, alpha: 0.42))
    ctx.addPath(CGPath(roundedRect: bar1, cornerWidth: barHeight / 2, cornerHeight: barHeight / 2, transform: nil))
    ctx.fillPath()
    ctx.setFillColor(CGColor(red: 0.22, green: 0.33, blue: 0.68, alpha: 0.28))
    ctx.addPath(CGPath(roundedRect: bar2, cornerWidth: barHeight / 2, cornerHeight: barHeight / 2, transform: nil))
    ctx.fillPath()

    ctx.restoreGState()

    // Crisp outer glass hairline border
    ctx.addPath(outerPath)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.36))
    ctx.setLineWidth(max(1.0, size * 0.004))
    ctx.strokePath()

    let cgImage = ctx.makeImage()!
    let out = NSMutableData()
    let dest = CGImageDestinationCreateWithData(out, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, cgImage, nil)
    CGImageDestinationFinalize(dest)
    return out as Data
}

let icnsChunks: [(tag: String, size: Int)] = [
    ("icp4", 16),
    ("ic11", 32),
    ("icp5", 32),
    ("ic12", 64),
    ("ic07", 128),
    ("ic13", 256),
    ("ic08", 256),
    ("ic14", 512),
    ("ic09", 512),
    ("ic10", 1024)
]

var cache: [Int: Data] = [:]
var body = Data()

for entry in icnsChunks {
    let pngData = cache[entry.size] ?? {
        let rendered = renderIcon(pixelSize: entry.size)
        cache[entry.size] = rendered
        return rendered
    }()
    let chunkLength = UInt32(8 + pngData.count).bigEndian
    body.append(contentsOf: entry.tag.utf8)
    withUnsafeBytes(of: chunkLength) { body.append(contentsOf: $0) }
    body.append(pngData)
}

var icnsData = Data()
icnsData.append(contentsOf: "icns".utf8)
let totalLength = UInt32(8 + body.count).bigEndian
withUnsafeBytes(of: totalLength) { icnsData.append(contentsOf: $0) }
icnsData.append(body)

try icnsData.write(to: outputURL, options: .atomic)
print("Generated valid ICNS at \(outputURL.path) (\(icnsData.count) bytes)")
