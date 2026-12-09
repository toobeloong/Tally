import AppKit
import CoreGraphics

let side: CGFloat = 1024
let outputPath = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "icon_1024.png"

let colorSpace = CGColorSpaceCreateDeviceRGB()
guard let ctx = CGContext(
    data: nil,
    width: Int(side),
    height: Int(side),
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else {
    fatalError("无法创建绘图上下文")
}

let topLeft = NSColor(srgbRed: 0.145, green: 0.404, blue: 1.000, alpha: 1).cgColor
let bottomRight = NSColor(srgbRed: 0.404, green: 0.263, blue: 0.910, alpha: 1).cgColor
if let gradient = CGGradient(
    colorsSpace: colorSpace,
    colors: [topLeft, bottomRight] as CFArray,
    locations: [0, 1]
) {
    ctx.drawLinearGradient(
        gradient,
        start: CGPoint(x: 0, y: side),
        end: CGPoint(x: side, y: 0),
        options: []
    )
}

if let glow = CGGradient(
    colorsSpace: colorSpace,
    colors: [
        NSColor(white: 1, alpha: 0.20).cgColor,
        NSColor(white: 1, alpha: 0).cgColor
    ] as CFArray,
    locations: [0, 1]
) {
    ctx.drawRadialGradient(
        glow,
        startCenter: CGPoint(x: side * 0.28, y: side * 0.86),
        startRadius: 0,
        endCenter: CGPoint(x: side * 0.28, y: side * 0.86),
        endRadius: side * 0.72,
        options: []
    )
}

NSGraphicsContext.saveGraphicsState()
let graphicsContext = NSGraphicsContext(cgContext: ctx, flipped: false)
NSGraphicsContext.current = graphicsContext
let fontSize = side * 0.50
let baseFont = NSFont.systemFont(ofSize: fontSize, weight: .black)
let roundedDescriptor = baseFont.fontDescriptor.withDesign(.rounded) ?? baseFont.fontDescriptor
let font = NSFont(descriptor: roundedDescriptor, size: fontSize) ?? baseFont
let attributes: [NSAttributedString.Key: Any] = [
    .font: font,
    .foregroundColor: NSColor.white
]
let text = NSAttributedString(string: "T", attributes: attributes)
let textSize = text.size()
text.draw(at: NSPoint(
    x: (side - textSize.width) / 2 - side * 0.035,
    y: (side - textSize.height) / 2 + side * 0.045
))
NSGraphicsContext.restoreGraphicsState()

let badgeRadius = side * 0.148
let badgeCenter = CGPoint(x: side * 0.745, y: side * 0.272)
ctx.setFillColor(NSColor(srgbRed: 1.000, green: 0.600, blue: 0.040, alpha: 1).cgColor)
ctx.fillEllipse(in: CGRect(
    x: badgeCenter.x - badgeRadius,
    y: badgeCenter.y - badgeRadius,
    width: badgeRadius * 2,
    height: badgeRadius * 2
))

ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.85).cgColor)
ctx.setLineWidth(side * 0.014)
ctx.strokeEllipse(in: CGRect(
    x: badgeCenter.x - badgeRadius,
    y: badgeCenter.y - badgeRadius,
    width: badgeRadius * 2,
    height: badgeRadius * 2
))

ctx.setStrokeColor(NSColor.white.cgColor)
ctx.setLineWidth(side * 0.040)
ctx.setLineCap(.round)
ctx.setLineJoin(.round)
ctx.move(to: CGPoint(x: badgeCenter.x - badgeRadius * 0.48, y: badgeCenter.y + badgeRadius * 0.03))
ctx.addLine(to: CGPoint(x: badgeCenter.x - badgeRadius * 0.10, y: badgeCenter.y - badgeRadius * 0.36))
ctx.addLine(to: CGPoint(x: badgeCenter.x + badgeRadius * 0.52, y: badgeCenter.y + badgeRadius * 0.38))
ctx.strokePath()

guard let image = ctx.makeImage() else {
    fatalError("无法生成图像")
}
let rep = NSBitmapImageRep(cgImage: image)
guard let data = rep.representation(using: .png, properties: [:]) else {
    fatalError("无法编码 PNG")
}
try data.write(to: URL(fileURLWithPath: outputPath))
print("wrote \(outputPath)")
