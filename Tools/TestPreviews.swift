// Generate stand-ins for offline smoke tests without shipping artwork.
import AppKit

let root = URL(fileURLWithPath: CommandLine.arguments[1])
let data = try Data(contentsOf: root.appendingPathComponent("feature.json"))
let catalog = try JSONDecoder().decode([[String]].self, from: data)
let context = CGContext(data: nil, width: 800, height: 600, bitsPerComponent: 8, bytesPerRow: 0,
  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
context.setFillColor(NSColor.systemBlue.cgColor)
context.fill(CGRect(x: 0, y: 0, width: 800, height: 600))
context.setFillColor(NSColor.systemYellow.cgColor)
context.fillEllipse(in: CGRect(x: 120, y: 100, width: 400, height: 400))
let fixture = NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .jpeg, properties: [:])!
for item in catalog {
  let name = item[11]
  precondition(name.range(of: "^[a-zA-Z0-9_-]+$", options: .regularExpression) != nil)
  try fixture.write(to: root.appendingPathComponent(name + ".jpg"), options: .atomic)
}

let architecture = try Data(contentsOf: root.appendingPathComponent("architecture.json"))
let buildings = try JSONDecoder().decode(Catalog.self, from: architecture).buildings
for view in buildings.flatMap(\.views) where view.bundled == true {
  precondition(view.page > 0)
  try fixture.write(to: root.appendingPathComponent("photo-\(view.page).jpg"), options: .atomic)
}

struct Catalog: Decodable {
  let buildings: [Building]
  struct Building: Decodable { let views: [View] }
  struct View: Decodable {
    let page: Int
    let bundled: Bool?
  }
}
