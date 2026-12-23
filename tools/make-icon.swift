// Draws the app icon: a hydrogen molecule, two joined spheres.
// Usage: swift tools/make-icon.swift  (writes Resources/AppIcon.icns)
import AppKit

func color(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

/// Draws on a 1024-point canvas. The plate follows Apple's 824-point icon grid.
func drawIcon(scale: CGFloat) {
    let plate = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = .black.withAlphaComponent(0.3)
    // Shadows ignore the drawing scale.
    shadow.shadowOffset = NSSize(width: 0, height: -10 * scale)
    shadow.shadowBlurRadius = 24 * scale
    shadow.set()
    color(0x3B4CC8).setFill()
    plate.fill()
    NSGraphicsContext.restoreGraphicsState()
    // A vertical gradient compresses far better than a slanted one.
    NSGradient(colors: [color(0x2B2F80), color(0x4A62DA), color(0x7DB4F7)])!.draw(in: plate, angle: 90)

    // Two atoms on a rising diagonal, the front one overlapping the other.
    drawAtom(center: NSPoint(x: 400, y: 412), radius: 178, light: color(0xC9DAFF), dark: color(0x7F9DF2), scale: scale)
    drawAtom(center: NSPoint(x: 614, y: 606), radius: 178, light: .white, dark: color(0xCFE0FF), scale: scale)
}

func drawAtom(center: NSPoint, radius: CGFloat, light: NSColor, dark: NSColor, scale: CGFloat) {
    let sphere = NSBezierPath(ovalIn: NSRect(
        x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius))
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = color(0x141A55, 0.45)
    shadow.shadowOffset = NSSize(width: -8 * scale, height: -14 * scale)
    shadow.shadowBlurRadius = 34 * scale
    shadow.set()
    dark.setFill()
    sphere.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(starting: light, ending: dark)!.draw(in: sphere, relativeCenterPosition: NSPoint(x: -0.3, y: 0.4))
}

func png(_ pixels: Int) -> Data {
    let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    let scale = NSAffineTransform()
    scale.scale(by: CGFloat(pixels) / 1024)
    scale.concat()
    drawIcon(scale: CGFloat(pixels) / 1024)
    return bitmap.representation(using: .png, properties: [:])!
}

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon-\(getpid()).iconset")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for size in [16, 32, 128, 256] {  // 512 pixels is plenty and keeps the app small
    try png(size).write(to: iconset.appendingPathComponent("icon_\(size)x\(size).png"))
    try png(size * 2).write(to: iconset.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", root.appendingPathComponent("Resources/AppIcon.icns").path]
try iconutil.run()
iconutil.waitUntilExit()
print(iconutil.terminationStatus == 0 ? "Wrote Resources/AppIcon.icns" : "iconutil failed", iconset.path)
exit(iconutil.terminationStatus)
