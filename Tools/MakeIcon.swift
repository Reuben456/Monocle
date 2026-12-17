import AppKit
import CoreGraphics

// Draws the app icon: a brass bezel around a disc of optical glass,
// with the session arc caught partway round.

let S = 1024
let cs = CGColorSpaceCreateDeviceRGB()

guard CommandLine.arguments.count > 1 else {
    FileHandle.standardError.write(Data("usage: makeicon <out.png>\n".utf8))
    exit(2)
}

guard let ctx = CGContext(data: nil, width: S, height: S,
                          bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
    exit(1)
}

func rgb(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> CGColor {
    CGColor(red: r, green: g, blue: b, alpha: a)
}

let full = CGFloat(S)
let inset: CGFloat = 92
let plate = CGRect(x: inset, y: inset, width: full - inset * 2, height: full - inset * 2)

ctx.saveGState()
ctx.addPath(CGPath(roundedRect: plate, cornerWidth: 190, cornerHeight: 190, transform: nil))
ctx.clip()

// the ground: deep glass, lit very slightly from above
if let g = CGGradient(colorsSpace: cs,
                      colors: [rgb(0.085, 0.115, 0.108), rgb(0.016, 0.028, 0.024)] as CFArray,
                      locations: [0, 1]) {
    ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: plate.maxY),
                           end: CGPoint(x: 0, y: plate.minY), options: [])
}

let mid = CGPoint(x: full / 2, y: full / 2)
let R: CGFloat = 298

// the disc of glass
ctx.saveGState()
ctx.addArc(center: mid, radius: R, startAngle: 0, endAngle: .pi * 2, clockwise: false)
ctx.clip()
if let g = CGGradient(colorsSpace: cs,
                      colors: [rgb(0.125, 0.157, 0.149), rgb(0.035, 0.055, 0.050)] as CFArray,
                      locations: [0, 1]) {
    ctx.drawRadialGradient(g,
                           startCenter: CGPoint(x: mid.x - R * 0.18, y: mid.y + R * 0.22),
                           startRadius: 0,
                           endCenter: mid, endRadius: R * 1.08, options: [])
}
// specular catch on the upper left
if let g = CGGradient(colorsSpace: cs,
                      colors: [rgb(1, 1, 1, 0.13), rgb(1, 1, 1, 0)] as CFArray,
                      locations: [0, 1]) {
    ctx.drawRadialGradient(g,
                           startCenter: CGPoint(x: mid.x - R * 0.34, y: mid.y + R * 0.40),
                           startRadius: 0,
                           endCenter: CGPoint(x: mid.x - R * 0.34, y: mid.y + R * 0.40),
                           endRadius: R * 0.78, options: [])
}
ctx.restoreGState()

// the bezel
ctx.setStrokeColor(rgb(0.796, 0.631, 0.384, 0.45))
ctx.setLineWidth(9)
ctx.addArc(center: mid, radius: R, startAngle: 0, endAngle: .pi * 2, clockwise: false)
ctx.strokePath()

// the session, caught partway round
ctx.setStrokeColor(rgb(0.835, 0.671, 0.408))
ctx.setLineWidth(26)
ctx.setLineCap(.round)
let start = CGFloat.pi / 2
ctx.addArc(center: mid, radius: R - 34,
           startAngle: start, endAngle: start - .pi * 2 * 0.62, clockwise: true)
ctx.strokePath()

// the tick where a session begins and ends
ctx.setStrokeColor(rgb(0.835, 0.671, 0.408, 0.85))
ctx.setLineWidth(7)
ctx.setLineCap(.butt)
ctx.move(to: CGPoint(x: mid.x, y: mid.y + R + 16))
ctx.addLine(to: CGPoint(x: mid.x, y: mid.y + R - 16))
ctx.strokePath()

ctx.restoreGState()

guard let image = ctx.makeImage() else { exit(1) }
let rep = NSBitmapImageRep(cgImage: image)
guard let png = rep.representation(using: .png, properties: [:]) else { exit(1) }
try png.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
