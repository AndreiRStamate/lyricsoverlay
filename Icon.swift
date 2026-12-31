import AppKit

let folder = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let n = base * scale
        let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        let context = NSGraphicsContext(bitmapImageRep: image)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        let factor = CGFloat(n) / 1024
        context.cgContext.scaleBy(x: factor, y: factor)
        let tile = NSBezierPath(roundedRect: NSRect(x: 96, y: 96, width: 832, height: 832),
                                xRadius: 185, yRadius: 185)
        NSGradient(starting: NSColor(srgbRed: 0.18, green: 0.10, blue: 0.52, alpha: 1),
                   ending: NSColor(srgbRed: 0.55, green: 0.36, blue: 1, alpha: 1))!.draw(in: tile, angle: 65)
        let heights: [CGFloat] = [96, 188, 304, 156, 258, 170, 90]
        for (index, h) in heights.enumerated() {
            NSColor.white.setFill()
            let x = 485 + CGFloat(index - 3) * 80
            NSBezierPath(roundedRect: NSRect(x: x, y: 585 - h/2, width: 54, height: h),
                         xRadius: 27, yRadius: 27).fill()
        }
        NSColor.white.withAlphaComponent(0.35).setFill()
        NSBezierPath(roundedRect: NSRect(x: 245, y: 295, width: 534, height: 55), xRadius: 28, yRadius: 28).fill()
        NSColor(srgbRed: 0.42, green: 1, blue: 0.84, alpha: 1).setFill()
        NSBezierPath(roundedRect: NSRect(x: 245, y: 295, width: 327, height: 55), xRadius: 28, yRadius: 28).fill()
        context.flushGraphics()
        NSGraphicsContext.restoreGraphicsState()
        let suffix = scale == 2 ? "@2x" : ""
        let file = folder.appendingPathComponent("icon_\(base)x\(base)\(suffix).png")
        try image.representation(using: .png, properties: [:])!.write(to: file)
    }
}
