#!/usr/bin/env swift
import AppKit
import Foundation

// Draws the Still Here app icon: the status dot itself, glowing on a dark
// ground, wrapped in the same dial the app shows. Run via `make_icon.sh`.

let outputDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."

/// Apple's icon shape is a superellipse, not a rounded rectangle.
func squircle(in rect: CGRect, n: CGFloat = 5.0) -> CGPath {
    let path = CGMutablePath()
    let a = rect.width / 2, b = rect.height / 2
    let cx = rect.midX, cy = rect.midY
    let steps = 720
    for i in 0...steps {
        let t = CGFloat(i) / CGFloat(steps) * 2 * .pi
        let ct = cos(t), st = sin(t)
        let x = cx + a * pow(abs(ct), 2 / n) * (ct < 0 ? -1 : 1)
        let y = cy + b * pow(abs(st), 2 / n) * (st < 0 ? -1 : 1)
        i == 0 ? path.move(to: CGPoint(x: x, y: y)) : path.addLine(to: CGPoint(x: x, y: y))
    }
    path.closeSubpath()
    return path
}

func drawIcon(size: CGFloat) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil,
                               pixelsWide: Int(size), pixelsHigh: Int(size),
                               bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    let gc = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = gc
    let ctx = gc.cgContext
    ctx.setShouldAntialias(true)

    let s = size
    // Apple's macOS icon grid: the body occupies ~80% of the canvas.
    let bodyInset = s * 0.0977
    let body = CGRect(x: bodyInset, y: bodyInset,
                      width: s - bodyInset * 2, height: s - bodyInset * 2)
    let shape = squircle(in: body)

    // Drop shadow under the body, the way macOS icons sit on the Dock.
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.012),
                  blur: s * 0.03,
                  color: NSColor.black.withAlphaComponent(0.35).cgColor)
    ctx.addPath(shape)
    ctx.setFillColor(NSColor.black.cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Charcoal ground so the green reads as a light source.
    ctx.saveGState()
    ctx.addPath(shape)
    ctx.clip()
    let ground = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                            colors: [NSColor(red: 0.145, green: 0.161, blue: 0.184, alpha: 1).cgColor,
                                     NSColor(red: 0.055, green: 0.063, blue: 0.078, alpha: 1).cgColor] as CFArray,
                            locations: [0, 1])!
    ctx.drawLinearGradient(ground,
                           start: CGPoint(x: body.minX, y: body.maxY),
                           end: CGPoint(x: body.maxX, y: body.minY),
                           options: [])

    let center = CGPoint(x: body.midX, y: body.midY)
    let green = NSColor(red: 0.22, green: 0.87, blue: 0.55, alpha: 1)

    // Glow.
    let glowRadius = body.width * 0.44
    let glow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                          colors: [green.withAlphaComponent(0.42).cgColor,
                                   green.withAlphaComponent(0.0).cgColor] as CFArray,
                          locations: [0, 1])!
    ctx.drawRadialGradient(glow, startCenter: center, startRadius: body.width * 0.10,
                           endCenter: center, endRadius: glowRadius, options: [])

    // The dial: a full faint track with a bright arc riding on it.
    let ringRadius = body.width * 0.335
    let ringWidth = body.width * 0.062
    ctx.setLineWidth(ringWidth)
    ctx.setLineCap(.round)
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.13).cgColor)
    ctx.addArc(center: center, radius: ringRadius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.strokePath()

    ctx.setStrokeColor(green.cgColor)
    ctx.addArc(center: center, radius: ringRadius,
               startAngle: .pi / 2, endAngle: .pi / 2 - .pi * 1.35, clockwise: true)
    ctx.strokePath()

    // The dot.
    let dotRadius = body.width * 0.155
    let core = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                          colors: [NSColor(red: 0.42, green: 0.95, blue: 0.68, alpha: 1).cgColor,
                                   NSColor(red: 0.11, green: 0.72, blue: 0.44, alpha: 1).cgColor] as CFArray,
                          locations: [0, 1])!
    ctx.saveGState()
    ctx.addEllipse(in: CGRect(x: center.x - dotRadius, y: center.y - dotRadius,
                              width: dotRadius * 2, height: dotRadius * 2))
    ctx.clip()
    ctx.drawLinearGradient(core,
                           start: CGPoint(x: center.x - dotRadius, y: center.y + dotRadius),
                           end: CGPoint(x: center.x + dotRadius, y: center.y - dotRadius),
                           options: [])
    ctx.restoreGState()

    // A soft top-light across the whole body, so it looks like glass.
    let sheen = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                           colors: [NSColor.white.withAlphaComponent(0.10).cgColor,
                                    NSColor.white.withAlphaComponent(0.0).cgColor] as CFArray,
                           locations: [0, 1])!
    ctx.drawLinearGradient(sheen,
                           start: CGPoint(x: body.midX, y: body.maxY),
                           end: CGPoint(x: body.midX, y: body.midY),
                           options: [])
    ctx.restoreGState()

    // Hairline rim.
    ctx.addPath(shape)
    ctx.setLineWidth(max(1, s * 0.0025))
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.09).cgColor)
    ctx.strokePath()

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let sizes: [(Int, String)] = [
    (16, "icon_16x16"), (32, "icon_16x16@2x"),
    (32, "icon_32x32"), (64, "icon_32x32@2x"),
    (128, "icon_128x128"), (256, "icon_128x128@2x"),
    (256, "icon_256x256"), (512, "icon_256x256@2x"),
    (512, "icon_512x512"), (1024, "icon_512x512@2x"),
]

for (px, name) in sizes {
    let rep = drawIcon(size: CGFloat(px))
    guard let data = rep.representation(using: .png, properties: [:]) else { continue }
    try data.write(to: URL(fileURLWithPath: "\(outputDir)/\(name).png"))
}

// A flat 1024 for App Store Connect, which wants no alpha and no rounding.
let marketing = drawIcon(size: 1024)
if let data = marketing.representation(using: .png, properties: [:]) {
    try data.write(to: URL(fileURLWithPath: "\(outputDir)/../marketing-1024.png"))
}
print("icons written to \(outputDir)")
