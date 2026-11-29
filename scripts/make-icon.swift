import AppKit

// Vẽ biểu tượng ứng dụng (giấy dán vàng, mấy dòng chữ, mũ cử nhân) rồi ghi bộ iconset vào assets/AppIcon.iconset.
// Chạy:  swift scripts/make-icon.swift && iconutil -c icns assets/AppIcon.iconset -o assets/AppIcon.icns

func render(pixels: Int) -> Data {
    let s = CGFloat(pixels)
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext

    let card = NSRect(x: s * 0.08, y: s * 0.08, width: s * 0.84, height: s * 0.84)
    let path = NSBezierPath(roundedRect: card, xRadius: s * 0.19, yRadius: s * 0.19)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.018), blur: s * 0.035,
                  color: NSColor.black.withAlphaComponent(0.28).cgColor)
    NSColor(srgbRed: 1.0, green: 0.953, blue: 0.545, alpha: 1).setFill()
    path.fill()
    ctx.restoreGState()

    path.addClip()
    let fold = NSBezierPath()
    fold.move(to: NSPoint(x: s * 0.92, y: s * 0.08 + s * 0.22))
    fold.line(to: NSPoint(x: s * 0.92 - s * 0.22, y: s * 0.08))
    fold.line(to: NSPoint(x: s * 0.92, y: s * 0.08))
    fold.close()
    NSColor(srgbRed: 0.93, green: 0.82, blue: 0.30, alpha: 1).setFill()
    fold.fill()

    NSColor(srgbRed: 0.20, green: 0.17, blue: 0.10, alpha: 0.55).setFill()
    for (i, w) in [0.50, 0.38, 0.44].enumerated() {
        let r = NSRect(x: s * 0.22, y: s * (0.38 - CGFloat(i) * 0.11), width: s * CGFloat(w), height: s * 0.045)
        NSBezierPath(roundedRect: r, xRadius: s * 0.022, yRadius: s * 0.022).fill()
    }

    if let base = NSImage(systemSymbolName: "graduationcap.fill", accessibilityDescription: nil),
       let sym = base.withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: s * 0.30, weight: .bold)) {
        let tinted = NSImage(size: sym.size, flipped: false) { rect in
            sym.draw(in: rect)
            NSColor(srgbRed: 0.72, green: 0.36, blue: 0.04, alpha: 1).set()
            rect.fill(using: .sourceAtop)
            return true
        }
        tinted.draw(in: NSRect(x: s * 0.22, y: s * 0.47, width: sym.size.width, height: sym.size.height))
    }
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let dir = URL(fileURLWithPath: "assets/AppIcon.iconset", isDirectory: true)
try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
let sizes: [(String, Int)] = [
    ("icon_16x16", 16), ("icon_16x16@2x", 32), ("icon_32x32", 32), ("icon_32x32@2x", 64),
    ("icon_128x128", 128), ("icon_128x128@2x", 256), ("icon_256x256", 256), ("icon_256x256@2x", 512),
    ("icon_512x512", 512), ("icon_512x512@2x", 1024),
]
for (name, px) in sizes {
    try render(pixels: px).write(to: dir.appendingPathComponent(name + ".png"))
}
print("Đã ghi \(sizes.count) ảnh vào \(dir.path)")
