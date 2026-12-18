import CoreImage
import QuartzCore

/// The original layer tracks input immediately. After the gesture, refine only
/// the visible area, with enough neighboring pixels for the Lanczos kernel.
@MainActor final class DetailLayer {
  private var pending: Task<Void, Never>?
  private weak var source: CALayer?
  private var previous = CGRect.null
  private var previousRegion = CGRect.null
  private var overlay: CALayer?

  func clear() {
    pending?.cancel()
    pending = nil
    previous = .null
    previousRegion = .null
    if let overlay {
      CATransaction.begin()
      CATransaction.setDisableActions(true)
      overlay.removeFromSuperlayer()
      source?.opacity = 1
      CATransaction.commit()
    }
    overlay = nil
    source = nil
  }

  func update(image: CGImage, painting: CALayer, visible: CGRect, ratio: CGFloat, animated: Bool) {
    let frame = painting.frame
    let region = visible.applying(
      CGAffineTransform(scaleX: CGFloat(image.width), y: CGFloat(image.height))
    )
    .insetBy(dx: -5, dy: -5).integral.intersection(painting.bounds)
    let target = CGRect(
      x: frame.minX + region.minX * frame.width / painting.bounds.width,
      y: frame.maxY - region.maxY * frame.height / painting.bounds.height,
      width: region.width * frame.width / painting.bounds.width,
      height: region.height * frame.height / painting.bounds.height)
    // Whole-pixel pans can keep the on-screen layer frame identical while changing its source.
    if ratio > 1, previous == target, previousRegion == region, source === painting, !animated {
      return
    }
    clear()
    guard ratio > 1, !region.isEmpty else { return }
    previous = target
    previousRegion = region
    source = painting
    pending = Task { [weak self, weak painting] in
      do { try await Task.sleep(for: .milliseconds(animated ? 295 : 105)) } catch { return }
      guard let detail = await Resampler.shared.enlarge(image, region, ratio),
        !Task.isCancelled, let self, let painting, let parent = painting.superlayer
      else { return }
      let layer = CALayer()
      layer.name = "Magnified detail"
      layer.frame = target
      layer.contents = detail
      CATransaction.begin()
      CATransaction.setDisableActions(true)
      parent.insertSublayer(layer, above: painting)
      // Replace the original, including for translucent images.
      painting.opacity = 0
      self.overlay = layer
      CATransaction.commit()
    }
  }
}

/// Serialize expensive GPU work and discard stale viewport requests.
private actor Resampler {
  static let shared = Resampler()
  private let context = CIContext(options: [.cacheIntermediates: false])
  func enlarge(_ image: CGImage, _ region: CGRect, _ ratio: CGFloat) -> CGImage? {
    guard !Task.isCancelled, let crop = image.cropping(to: region) else { return nil }
    let w = (region.width * ratio).rounded()
    let h = (region.height * ratio).rounded()
    let scale = h / region.height
    let output = CIImage(cgImage: crop).clampedToExtent()
      .applyingFilter(
        "CILanczosScaleTransform",
        parameters: [
          kCIInputScaleKey: scale, kCIInputAspectRatioKey: (w / region.width) / scale,
        ])
    let space =
      image.colorSpace?.model == .rgb ? image.colorSpace : CGColorSpace(name: CGColorSpace.sRGB)
    return context.createCGImage(
      output, from: CGRect(x: 0, y: 0, width: w, height: h),
      format: image.bitsPerComponent > 8 ? .RGBAh : .RGBA8, colorSpace: space)
  }
}
