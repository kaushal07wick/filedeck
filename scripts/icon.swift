import AppKit

let output = URL(fileURLWithPath: ".build/FileDeck.iconset", isDirectory: true)
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

func draw(size: Int) -> Data {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    let scale = CGFloat(size) / 1024
    NSGraphicsContext.current!.cgContext.scaleBy(x: scale, y: scale)
    let tile = NSBezierPath(roundedRect: NSRect(x: 92, y: 92, width: 840, height: 840), xRadius: 194, yRadius: 194)
    NSGradient(starting: NSColor(srgbRed: 0.08, green: 0.28, blue: 0.34, alpha: 1),
               ending: NSColor(srgbRed: 0.025, green: 0.09, blue: 0.17, alpha: 1))!.draw(in: tile, angle: -85)
    for (index, color) in [NSColor.systemOrange, .white, NSColor(srgbRed: 0.08, green: 0.8, blue: 0.75, alpha: 1)].enumerated() {
        NSGraphicsContext.saveGraphicsState()
        let context = NSGraphicsContext.current!.cgContext
        context.translateBy(x: 512, y: 455)
        context.rotate(by: CGFloat(2 - index) * 0.145)
        context.translateBy(x: -512, y: -455 + CGFloat(2 - index) * 60)
        let card = NSBezierPath(roundedRect: NSRect(x: 220, y: 238, width: 584, height: 388), xRadius: 58, yRadius: 58)
        color.setFill()
        card.fill()
        if index == 2 {
            NSColor(srgbRed: 0.02, green: 0.25, blue: 0.29, alpha: 1).setFill()
            for (y, width) in [(481, 270), (397, 170)] {
                NSBezierPath(roundedRect: NSRect(x: 299, y: y, width: width, height: 44), xRadius: 22, yRadius: 22).fill()
            }
        }
        NSGraphicsContext.restoreGraphicsState()
    }
    return bitmap.representation(using: .png, properties: [:])!
}

for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(size)x\(size)\(scale == 1 ? "" : "@2x").png"
        try draw(size: size * scale).write(to: output.appendingPathComponent(name))
    }
}
