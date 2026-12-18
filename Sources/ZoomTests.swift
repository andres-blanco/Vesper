#if DEBUG
  import AppKit
  import ImageIO

  @MainActor enum ZoomTests {
    static func run() {
      let sizes = [
        CGSize(width: 320, height: 199), CGSize(width: 2072, height: 4000),
        CGSize(width: 16001, height: 177), CGSize(width: 900, height: 1600),
      ]
      for size in sizes {
        for backing: CGFloat in [1, 2] {
          for view in [
            CGSize(width: 120, height: 150), CGSize(width: 1340, height: 880),
            CGSize(width: 743, height: 1031), CGSize(width: 3840, height: 2160),
          ] {
            let geometry = PaintingScale(pixels: size, viewport: view, backing: backing)
            let fit = geometry.size(at: 1)
            assert(fit.width <= view.width + 0.0001 && fit.height <= view.height + 0.0001)
            let native = geometry.nativeZoom
            assert(geometry.size(at: native) == geometry.native)
            assert(geometry.size(at: 1).width <= geometry.native.width)
            assert(geometry.maximum == 4 * native)
            let end = geometry.size(at: 1e8)
            assert(end.width * backing == size.width * 4 && end.height * backing == size.height * 4)
            let beyond = geometry.magnified(from: native * 0.99, factor: 1.2)
            assert(beyond > native)
            assert(geometry.magnified(from: native * 3, factor: 1.15) < native * 3.45)
            assert(
              geometry.magnified(from: geometry.maximum, factor: 0.9) == geometry.maximum * 0.9)
            let once = geometry.magnified(from: native, factor: 5)
            var z = native
            for _ in 0..<120 {
              let next = geometry.magnified(from: z, factor: pow(CGFloat(5), 1 / CGFloat(120)))
              assert(next > z && next <= geometry.maximum)
              z = next
            }
            assert(abs(once - z) < 1e-8)
            assert(geometry.magnified(from: z, factor: 1000) == geometry.maximum)
            assert(geometry.magnified(from: geometry.maximum, factor: 1.2) == geometry.maximum)
          }
        }
      }
      // Exercise both the ImageIO decoder and the layer actually used by the viewer.
      let context = CGContext(
        data: nil, width: 16001, height: 177, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
      let bytes = NSMutableData()
      let dest = CGImageDestinationCreateWithData(bytes, "public.png" as CFString, 1, nil)!
      CGImageDestinationAddImage(dest, context.makeImage()!, nil)
      assert(CGImageDestinationFinalize(dest))
      let full = decode(bytes as Data)!
      assert(full.width == 16001 && full.height == 177)
      let small = decode(bytes as Data, 128)!
      let scene = PaintingView(Lens())
      scene.frame = CGRect(x: 0, y: 0, width: 240, height: 180)
      scene.show(small, preview: true)
      assert(scene.zoom == 1 && scene.frameOfArt.size == scene.scale.native)
      scene.magnify(1000, scene.center, false)
      assert(scene.zoom == 4)
      scene.focus(CGRect(x: 0.74, y: 0.49, width: 0.0001, height: 0.0001), false)
      scene.show(full)
      assert(scene.painting is PaintingTiles && scene.zoom > 25)
      assert(scene.frameOfArt.size == scene.scale.size(at: scene.scale.maximum))
      assert(abs(scene.visible.midX - 0.74005) < 0.001)
      scene.setFrameSize(CGSize(width: 1120, height: 540))
      scene.layout()
      assert(scene.zoom == scene.scale.maximum)
      scene.reset()
      scene.magnify(2000, scene.center, false)
      assert(scene.frameOfArt.size == scene.scale.size(at: scene.scale.maximum))
      print("Zoom geometry, preview, original, restored focus, resize and tiled source passed")
    }

    static func checkPanning(_ lens: Lens) async {
      guard let canvas = lens.canvas else { preconditionFailure("No canvas") }
      func detail() -> CALayer? {
        canvas.painting.superlayer?.sublayers?.first { $0.name == "Magnified detail" }
      }
      canvas.reset()
      canvas.magnify(1000, canvas.center, false)
      for _ in 0..<80 where detail() == nil { try? await Task.sleep(for: .milliseconds(50)) }
      guard let first = detail() else { preconditionFailure("Missing refined crop") }
      canvas.offset.y += 32
      canvas.render()
      assert(detail() == nil && canvas.painting.opacity == 1)
      for _ in 0..<80 where detail() == nil { try? await Task.sleep(for: .milliseconds(50)) }
      assert(detail() != nil && detail() !== first)
      canvas.reset()
      assert(detail() == nil && canvas.painting.opacity == 1)
      print("Pan refresh and return to fit passed")
    }

    static func checkActualView(_ lens: Lens) {
      guard let canvas = lens.canvas, let image = lens.image else {
        preconditionFailure("No image")
      }
      canvas.nativeSize()
      let rect = canvas.convertToBacking(canvas.frameOfArt)
      let layerRect = canvas.convertToBacking(canvas.painting.frame)
      assert(rect.origin.x.rounded() == rect.origin.x && rect.origin.y.rounded() == rect.origin.y)
      assert(rect.width == CGFloat(image.width) && rect.height == CGFloat(image.height))
      assert(
        abs(layerRect.width - rect.width) < 0.001 && abs(layerRect.height - rect.height) < 0.001)
      canvas.step(1.45)
      assert(canvas.zoom > canvas.scale.nativeZoom)
      canvas.magnify(1000, canvas.center, false)
      let before = canvas.frameOfArt
      let limit = canvas.convertToBacking(canvas.painting.frame)
      assert(limit.width == 4 * rect.width && limit.height == 4 * rect.height)
      canvas.magnify(4, .zero, false)
      assert(canvas.frameOfArt == before)
      canvas.magnify(0.9, canvas.center, false)
      assert(canvas.zoom < canvas.scale.maximum)
      print("4× upper bound verified at \(Int(limit.width)) × \(Int(limit.height)) backing pixels")
      print(
        "1:1 layer verified at \(Int(layerRect.width)) × \(Int(layerRect.height)), scale \(canvas.window?.backingScaleFactor ?? 0)"
      )
    }
  }
#endif
