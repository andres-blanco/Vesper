// Run from the project root to rebuild Assets/Vesper.icns:
// mkdir -p build
// export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
// xcrun swiftc Sources/VesperMark.swift Tools/RenderIcon.swift -o build/render-vesper
// build/render-vesper
import SwiftUI

@main
enum RenderIcon {
  static let space = CGColorSpace(name: CGColorSpace.sRGB)!

  static func color(_ hex: Int, alpha: CGFloat = 1) -> CGColor {
    CGColor(
      colorSpace: space,
      components: [
        CGFloat(hex >> 16) / 255, CGFloat(hex >> 8 & 255) / 255, CGFloat(hex & 255) / 255, alpha,
      ])!
  }

  static func render(_ pixels: Int) throws -> Data {
    let c = CGContext(
      data: nil, width: pixels, height: pixels, bitsPerComponent: 8,
      bytesPerRow: pixels * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    let edge: CGFloat = pixels == 16 ? 1 : (CGFloat(pixels) * 0.098).rounded()
    let scale = (CGFloat(pixels) - 2 * edge) / 100
    c.translateBy(x: edge, y: CGFloat(pixels) - edge)
    c.scaleBy(x: scale, y: -scale)
    func wash(_ colors: [Int], _ start: CGFloat, _ end: CGFloat) {
      let ramp = CGGradient(
        colorsSpace: space, colors: colors.map { color($0) } as CFArray, locations: nil)!
      c.drawLinearGradient(
        ramp, start: CGPoint(x: 0, y: start), end: CGPoint(x: 0, y: end),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }

    let tile = RoundedRectangle(cornerRadius: 22.5, style: .continuous)
      .path(in: CGRect(x: 0, y: 0, width: 100, height: 100)).cgPath
    c.saveGState()
    c.setShadow(
      offset: CGSize(width: 0, height: -scale * 1.6), blur: scale * 2.5,
      color: color(0, alpha: 0.32))
    c.addPath(tile)
    c.fillPath()
    c.restoreGState()
    c.addPath(tile)
    c.clip()
    wash([0x282b4a, 0x181830, 0x090e1e], 0, 100)
    let light = CGGradient(
      colorsSpace: space,
      colors: [color(0xff8643, alpha: 0.20), color(0xd53524, alpha: 0)] as CFArray, locations: nil)!
    let center = CGPoint(x: 50, y: 47)
    c.drawRadialGradient(
      light, startCenter: center, startRadius: 13, endCenter: center,
      endRadius: 52, options: [.drawsBeforeStartLocation])
    c.addPath(tile)
    c.setStrokeColor(color(0xffefcf, alpha: 0.27))
    c.setLineWidth(0.65)
    c.strokePath()

    c.translateBy(x: 9, y: pixels == 16 ? 12 : 15)
    c.saveGState()
    c.addPath(VesperMark.sunset.cgPath)
    c.clip()
    wash([0xffb64b, 0xe7552a, 0xab201f], 0, 44)
    // Keep the halo smooth at Finder's smallest sizes.
    if pixels >= 64 {
      c.saveGState()
      c.translateBy(x: 41, y: 36)
      for i in -3...3 {
        c.saveGState()
        c.rotate(by: CGFloat(i) * .pi / 10)
        c.move(to: .zero)
        c.addLine(to: CGPoint(x: -3.15, y: -40))
        c.addLine(to: CGPoint(x: 3.15, y: -40))
        c.closePath()
        c.clip()
        wash([0xffdf8f, 0xff8137, 0xdb3928], -36, 0)
        c.restoreGState()
      }
      c.restoreGState()
    }
    c.addEllipse(in: CGRect(x: 24, y: 19, width: 34, height: 34))
    c.clip()
    wash([0xffffdf, 0xffbc4b], 19, 47)
    c.restoreGState()

    if pixels == 16 { c.translateBy(x: 0, y: 5) }
    c.addPath(VesperMark.valley.cgPath)
    c.clip()
    wash([0xfff5cc, 0xffcf78, 0xd88b39], 27, 72)
    c.clip(to: CGRect(x: 0, y: 27, width: 41, height: 45))
    wash([0xfff0c2, 0xeeb46a, 0xbc602e], 27, 72)
    // Add a fine, reproducible paper grain only on opaque pixels.
    if pixels >= 128, let bytes = c.data?.assumingMemoryBound(to: UInt8.self) {
      var seed: UInt32 = 12345
      for i in stride(from: 0, to: pixels * pixels * 4, by: 4) where bytes[i + 3] == 255 {
        seed = 1_664_525 &* seed &+ 1_013_904_223
        let grain = Int(seed >> 29) - Int((seed >> 26) & 7)
        for j in i...i + 2 {
          bytes[j] = UInt8(clamping: Int(bytes[j]) + grain)
        }
      }
    }
    return NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!
  }

  static func main() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let icons = folder.appendingPathComponent("Vesper.iconset")
    try FileManager.default.createDirectory(at: icons, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    for size in [16, 32, 128, 256, 512] {
      for scale in 1...2 {
        let suffix = scale == 1 ? "" : "@2x"
        let file = icons.appendingPathComponent("icon_\(size)x\(size)\(suffix).png")
        try render(size * scale).write(to: file)
      }
    }
    let pack = Process()
    pack.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
    pack.arguments = ["-c", "icns", icons.path]
    try pack.run()
    pack.waitUntilExit()
    guard pack.terminationStatus == 0 else { throw CocoaError(.fileWriteUnknown) }
    try Data(contentsOf: folder.appendingPathComponent("Vesper.icns")).write(
      to: URL(fileURLWithPath: "Assets/Vesper.icns"), options: .atomic)
  }
}
