import Foundation
import CoreGraphics
import ImageIO

let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon.png"
let size = 1024
let space = CGColorSpace(name: CGColorSpace.sRGB)!

func rgb(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> CGColor {
    CGColor(colorSpace: space, components: [CGFloat(r/255), CGFloat(g/255), CGFloat(b/255), CGFloat(a)])!
}

guard let ctx = CGContext(data: nil, width: size, height: size,
                          bitsPerComponent: 8, bytesPerRow: 0, space: space,
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
    FileHandle.standardError.write(Data("could not create the drawing context\n".utf8))
    exit(1)
}

let S = CGFloat(size)
let inset = S * 0.086
let plate = CGRect(x: inset, y: inset, width: S - inset * 2, height: S - inset * 2)
let center = CGPoint(x: S / 2, y: S / 2)
let r = S * 0.288

// the squircle ground
ctx.saveGState()
ctx.addPath(CGPath(roundedRect: plate,
                   cornerWidth: plate.width * 0.2237,
                   cornerHeight: plate.width * 0.2237, transform: nil))
ctx.clip()
let ground = CGGradient(colorsSpace: space,
                        colors: [rgb(20, 28, 26), rgb(5, 8, 7)] as CFArray,
                        locations: [0, 1])!
ctx.drawRadialGradient(ground,
                       startCenter: CGPoint(x: S * 0.40, y: S * 0.70), startRadius: 0,
                       endCenter: center, endRadius: S * 0.66,
                       options: [.drawsAfterEndLocation])

// the glass field
ctx.saveGState()
ctx.addEllipse(in: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
ctx.clip()
let glass = CGGradient(colorsSpace: space,
                       colors: [rgb(34, 45, 43), rgb(9, 14, 13)] as CFArray,
                       locations: [0, 1])!
ctx.drawRadialGradient(glass,
                       startCenter: CGPoint(x: center.x - r * 0.34, y: center.y + r * 0.40), startRadius: 0,
                       endCenter: center, endRadius: r * 1.12,
                       options: [.drawsAfterEndLocation])
ctx.restoreGState()

// the bezel
ctx.setLineWidth(S * 0.017)
ctx.setStrokeColor(rgb(203, 161, 98, 0.55))
ctx.addEllipse(in: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
ctx.strokePath()

// the session arc, running clockwise from twelve
ctx.setLineWidth(S * 0.030)
ctx.setLineCap(.round)
ctx.setStrokeColor(rgb(230, 196, 142))
ctx.addArc(center: center, radius: r,
           startAngle: .pi / 2, endAngle: .pi / 2 - (115 * .pi / 180), clockwise: true)
ctx.strokePath()
ctx.restoreGState()

guard let image = ctx.makeImage(),
      let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: out) as CFURL,
                                                 "public.png" as CFString, 1, nil) else {
    FileHandle.standardError.write(Data("could not write \(out)\n".utf8))
    exit(1)
}
CGImageDestinationAddImage(dest, image, nil)
guard CGImageDestinationFinalize(dest) else {
    FileHandle.standardError.write(Data("could not finalize \(out)\n".utf8))
    exit(1)
}
print("icon -> \(out)")
