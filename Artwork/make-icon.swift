// Draws the Settings icon in the style of iOS 18's dark icons: blue "3D" on a
// near-black tile with continuous corners. Everything is vector, so each size is
// rendered directly rather than scaled from one bitmap.
//
// Usage: swift Artwork/make-icon.swift <output directory>
// Writes icon-master.png (1024 px), icon.png, icon@2x.png, and icon@3x.png.
// "3D" is set in the system font (San Francisco) of the Mac that runs this.

import AppKit
import CoreGraphics
import CoreText
import Foundation

let outputDirectory = URL(fileURLWithPath: CommandLine.arguments.count > 1
    ? CommandLine.arguments[1] : FileManager.default.currentDirectoryPath)

// Blue lettering on either end of the near-black gradient measures at least
// 4.5:1 (4.58 at the lighter top, 5.6 at the bottom).
let tileTop: UInt32 = 0x2C2C2E
let tileBottom: UInt32 = 0x1C1C1E
let letterColor: UInt32 = 0x4A93FF

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

// A superellipse-cornered rectangle, close to Apple's continuous corners.
func continuousRect(_ rect: CGRect, radius: CGFloat, exponent: CGFloat = 5) -> CGPath {
    let path = CGMutablePath()
    let steps = 90
    // Corner centers, walked counterclockwise from the bottom right.
    let corners: [(CGPoint, CGFloat)] = [
        (CGPoint(x: rect.maxX - radius, y: rect.minY + radius), -.pi / 2),
        (CGPoint(x: rect.maxX - radius, y: rect.maxY - radius), 0),
        (CGPoint(x: rect.minX + radius, y: rect.maxY - radius), .pi / 2),
        (CGPoint(x: rect.minX + radius, y: rect.minY + radius), .pi),
    ]
    for (index, (center, start)) in corners.enumerated() {
        for step in 0...steps {
            let angle = start + CGFloat(step) / CGFloat(steps) * (.pi / 2)
            let c = cos(angle), s = sin(angle)
            let point = CGPoint(x: center.x + radius * copysign(pow(abs(c), 2 / exponent), c),
                                y: center.y + radius * copysign(pow(abs(s), 2 / exponent), s))
            if index == 0 && step == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
    }
    path.closeSubpath()
    return path
}

func render(pixels: Int) -> CGImage {
    let size = CGFloat(pixels), u = size / 100
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8,
                            bytesPerRow: 0, space: space,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * u, y: y * u) }

    // Tile: the whole canvas is the icon's continuous outline.
    context.addPath(continuousRect(CGRect(x: 0, y: 0, width: size, height: size), radius: size / 2))
    context.clip()
    let gradient = CGGradient(colorsSpace: space, colors: [color(tileTop), color(tileBottom)] as CFArray,
                              locations: [0, 1])!
    context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: size), end: .zero, options: [])

    // "3D", centered optically by its drawn bounds.
    let text = CTLineCreateWithAttributedString(NSAttributedString(string: "3D", attributes: [
        .font: NSFont.systemFont(ofSize: 50 * u, weight: .heavy),
        .foregroundColor: NSColor(cgColor: color(letterColor))!,
        .kern: -0.6 * u,
    ]))
    let bounds = CTLineGetImageBounds(text, context)
    context.textPosition = CGPoint(x: (size - bounds.width) / 2 - bounds.minX,
                                   y: (size - bounds.height) / 2 - bounds.minY)
    CTLineDraw(text, context)
    return context.makeImage()!
}

func write(_ image: CGImage, to name: String) throws {
    guard let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
        throw NSError(domain: "make-icon", code: 1)
    }
    try data.write(to: outputDirectory.appendingPathComponent(name))
}

try write(render(pixels: 1024), to: "icon-master.png")
try write(render(pixels: 29), to: "icon.png")
try write(render(pixels: 58), to: "icon@2x.png")
try write(render(pixels: 87), to: "icon@3x.png")
