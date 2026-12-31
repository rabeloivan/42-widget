#!/usr/bin/env swift
// Draws the app icon: run it from anywhere after editing the pixels or colors below.
import AppKit

// A keycap that fills the icon: W frame, B base, T shaded top edge, F face, # digits.
let pixels = [
    "WWWWWWWWWWWWWWWWWWWWWW",
    "WWWTTTTTTTTTTTTTTTTWWW",
    "WWTFFFFFFFFFFFFFFFFTWW",
    "WTFFFFFFFFFFFFFFFFFFTW",
    "WFFFFFFFFFFFFFFFFFFFFW",
    "WFFF##FF##FF#####FFFFW",
    "WFFF##FF##FF######FFFW",
    "WFFF##FF##FFFFFF##FFFW",
    "WFFF##FF##FFFFFF##FFFW",
    "WFFF######FFF####FFFFW",
    "WFFF######FF####FFFFFW",
    "WFFFFFFF##FF##FFFFFFFW",
    "WFFFFFFF##FF##FFFFFFFW",
    "WFFFFFFF##FF######FFFW",
    "WFFFFFFF##FF######FFFW",
    "WFFFFFFFFFFFFFFFFFFFFW",
    "WFFFFFFFFFFFFFFFFFFFFW",
    "BWFFFFFFFFFFFFFFFFFFWB",
    "BWWFFFFFFFFFFFFFFFFWWB",
    "BBBWWWWWWWWWWWWWWWWBBB",
    "BBBBBBBBBBBBBBBBBBBBBB",
    "BBBBBBBBBBBBBBBBBBBBBB",
]
func color(_ hex: Int) -> CGColor {
    CGColor(
        srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
        blue: CGFloat(hex & 255) / 255, alpha: 1)
}
let palette: [Character: CGColor] = [
    "W": color(0xE9F0FA), "B": color(0x9193B8), "T": color(0x1B1D2B), "F": color(0x2B333B), "#": color(0x54BABF),
]

func canvas(size: Int, opaque: Bool) -> CGContext {
    CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: (opaque ? CGImageAlphaInfo.noneSkipLast : .premultipliedLast).rawValue)!
}

/// iOS masks the corners itself; macOS expects them drawn, with a margin.
func icon(mac: Bool) -> CGImage {
    let context = canvas(size: 1024, opaque: !mac)
    let frame = mac ? CGRect(x: 100, y: 100, width: 824, height: 824) : CGRect(x: 0, y: 0, width: 1024, height: 1024)
    if mac {
        context.addPath(CGPath(roundedRect: frame, cornerWidth: 185, cornerHeight: 185, transform: nil))
        context.clip()
    }
    // Whole-point edges, so no seams show between pixels.
    func edge(_ index: Int) -> CGFloat { (CGFloat(index) * frame.width / CGFloat(pixels.count)).rounded() }
    for (row, line) in pixels.enumerated() {
        for (column, pixel) in line.enumerated() {
            context.setFillColor(palette[pixel]!)
            context.fill(
                CGRect(
                    x: frame.minX + edge(column), y: frame.maxY - edge(row + 1),
                    width: edge(column + 1) - edge(column), height: edge(row + 1) - edge(row)))
        }
    }
    return context.makeImage()!
}

/// Shrinks the full-size image: drawing the pixels at a small size leaves seams between them.
func resized(_ image: CGImage, to size: Int) -> CGImage {
    let context = canvas(size: size, opaque: false)
    context.interpolationQuality = .high
    context.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
    return context.makeImage()!
}

let folder = URL(filePath: #filePath).deletingLastPathComponent()
    .appending(path: "../App/Assets.xcassets/AppIcon.appiconset").standardizedFileURL
func save(_ image: CGImage, _ name: String) throws {
    try NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!.write(to: folder.appending(path: name))
}

var images: [[String: String]] = [["idiom": "universal", "platform": "ios", "size": "1024x1024", "filename": "ios.png"]]
try save(icon(mac: false), "ios.png")
let macIcon = icon(mac: true)
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "mac-\(points)@\(scale)x.png"
        try save(resized(macIcon, to: points * scale), name)
        images.append(["idiom": "mac", "size": "\(points)x\(points)", "scale": "\(scale)x", "filename": name])
    }
}
let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
    .write(to: folder.appending(path: "Contents.json"))
