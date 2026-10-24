#!/usr/bin/env swift
// Renders the Unreel app icon and logo mark as PNG files.
// Usage: swift tools/generate_icon.swift <output-dir>

import AppKit

let outputDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."

// Brand palette
let coral = NSColor(srgbRed: 1.00, green: 0.37, blue: 0.43, alpha: 1)
let violet = NSColor(srgbRed: 0.55, green: 0.36, blue: 0.96, alpha: 1)
let backgroundTop = NSColor(srgbRed: 0.11, green: 0.07, blue: 0.20, alpha: 1)
let backgroundBottom = NSColor(srgbRed: 0.03, green: 0.02, blue: 0.06, alpha: 1)

/// Draws the mark (vertical video frame with play triangle, crossed by a slash) into a square of `size`.
func drawMark(in rect: NSRect, context: CGContext, cutoutColor: NSColor?) {
    let s = rect.width
    let gradient = NSGradient(starting: coral, ending: violet)!

    // Vertical "short video" frame
    let frameRect = NSRect(x: rect.minX + s * 0.29, y: rect.minY + s * 0.20, width: s * 0.42, height: s * 0.60)
    let frame = NSBezierPath(roundedRect: frameRect, xRadius: s * 0.09, yRadius: s * 0.09)
    frame.lineWidth = s * 0.055

    // Play triangle
    let cx = frameRect.midX + s * 0.015
    let cy = frameRect.midY
    let t = s * 0.115
    let play = NSBezierPath()
    play.move(to: NSPoint(x: cx - t * 0.8, y: cy + t))
    play.line(to: NSPoint(x: cx + t, y: cy))
    play.line(to: NSPoint(x: cx - t * 0.8, y: cy - t))
    play.close()
    play.lineJoinStyle = .round

    // Diagonal slash from top-left to bottom-right
    let slash = NSBezierPath()
    slash.move(to: NSPoint(x: rect.minX + s * 0.20, y: rect.minY + s * 0.80))
    slash.line(to: NSPoint(x: rect.minX + s * 0.80, y: rect.minY + s * 0.20))
    slash.lineCapStyle = .round

    // Paint frame + play through the gradient using a clip of their outline
    context.saveGState()
    let strokedFrame = frame.cgPath.copy(strokingWithWidth: frame.lineWidth, lineCap: .round, lineJoin: .round, miterLimit: 10)
    let combined = CGMutablePath()
    combined.addPath(strokedFrame)
    combined.addPath(play.cgPath)
    context.addPath(combined)
    context.clip()
    gradient.draw(in: rect, angle: -45)
    context.restoreGState()

    // Cut a gap around the slash so it reads as "crossed out"
    if let cutoutColor {
        cutoutColor.setStroke()
        slash.lineWidth = s * 0.115
        slash.stroke()
    } else {
        context.saveGState()
        context.setBlendMode(.clear)
        slash.lineWidth = s * 0.115
        slash.stroke()
        context.restoreGState()
    }

    context.saveGState()
    let strokedSlash = slash.cgPath.copy(strokingWithWidth: s * 0.055, lineCap: .round, lineJoin: .round, miterLimit: 10)
    context.addPath(strokedSlash)
    context.clip()
    gradient.draw(in: rect, angle: -45)
    context.restoreGState()
}

func makeBitmap(size: Int, draw: (NSRect, CGContext) -> Void) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = ctx
    draw(NSRect(x: 0, y: 0, width: size, height: size), ctx.cgContext)
    NSGraphicsContext.restoreGraphicsState()
    return rep
}

func render(size: Int, to path: String, draw: (NSRect, CGContext) -> Void) {
    let rep = makeBitmap(size: size, draw: draw)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
    print("wrote \(path)")
}

func markImage(size: Int) -> NSImage {
    let rep = makeBitmap(size: size) { rect, context in drawMark(in: rect, context: context, cutoutColor: nil) }
    let image = NSImage(size: NSSize(width: size, height: size))
    image.addRepresentation(rep)
    return image
}

// App icon: full-bleed background (iOS applies the corner mask itself), no alpha.
render(size: 1024, to: "\(outputDir)/AppIcon.png") { rect, context in
    NSGradient(starting: backgroundTop, ending: backgroundBottom)!.draw(in: rect, angle: -90)
    // Soft glow behind the mark
    let glow = NSGradient(colors: [violet.withAlphaComponent(0.35), violet.withAlphaComponent(0)])!
    glow.draw(fromCenter: NSPoint(x: rect.midX, y: rect.midY), radius: 0,
              toCenter: NSPoint(x: rect.midX, y: rect.midY), radius: rect.width * 0.48, options: [])
    let inset = rect.insetBy(dx: rect.width * 0.06, dy: rect.width * 0.06)
    markImage(size: Int(inset.width)).draw(in: inset)
}

// Logo mark on transparent background (used in-app and in docs).
render(size: 512, to: "\(outputDir)/LogoMark.png") { rect, context in
    drawMark(in: rect, context: context, cutoutColor: nil)
}
