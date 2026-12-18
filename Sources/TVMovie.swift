import AVFoundation
import CoreGraphics

/// Encode only the chosen images. Do not capture the display or include app UI.
struct TVMovie {
  let url: URL
  let works: [Work]
  let interval: Int
  let previewCount: Int
  var duration: Int { works.count * interval }

  static func frame(_ image: CGImage, width: Int, height: Int) throws -> CVPixelBuffer {
    var buffer: CVPixelBuffer?
    let settings: [String: Any] = [
      kCVPixelBufferCGImageCompatibilityKey as String: true,
      kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
      kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any],
    ]
    guard
      CVPixelBufferCreate(
        nil, width, height, kCVPixelFormatType_32BGRA, settings as CFDictionary, &buffer)
        == kCVReturnSuccess, let buffer
    else { throw Problem.reason("Unable to allocate a TV frame.") }
    CVPixelBufferLockBaseAddress(buffer, [])
    defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
    guard
      let ctx = CGContext(
        data: CVPixelBufferGetBaseAddress(buffer), width: width, height: height,
        bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue
          | CGBitmapInfo.byteOrder32Little.rawValue)
    else { throw Problem.reason("Unable to create the TV canvas.") }
    let stage = CGRect(x: 0, y: 0, width: width, height: height)
    ctx.setFillColor(gray: 0, alpha: 1)
    ctx.fill(stage)
    let rect = AVMakeRect(
      aspectRatio: CGSize(width: image.width, height: image.height), insideRect: stage)
    ctx.interpolationQuality = .high
    ctx.draw(image, in: rect)
    return buffer
  }

  static func render(
    _ items: [Work], interval: Int, uhd: Bool,
    progress: @escaping @MainActor (Int) -> Void
  ) async throws -> TVMovie {
    guard !items.isEmpty, interval > 0 else { throw Problem.reason("Choose a painting first.") }
    let url = fm.temporaryDirectory.appendingPathComponent("Vesper-\(UUID().uuidString).mp4")
    let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
    var completed = false
    defer {
      if !completed {
        if writer.status == .writing { writer.cancelWriting() }
        try? fm.removeItem(at: url)
      }
    }
    let width = uhd ? 3840 : 1920
    let height = uhd ? 2160 : 1080
    let settings: [String: Any] = [
      AVVideoCodecKey: uhd ? AVVideoCodecType.hevc : AVVideoCodecType.h264,
      AVVideoWidthKey: width, AVVideoHeightKey: height,
      AVVideoCompressionPropertiesKey: [
        AVVideoAverageBitRateKey: uhd ? 16_000_000 : 8_000_000,
        AVVideoExpectedSourceFrameRateKey: 1,
        AVVideoAllowFrameReorderingKey: false, AVVideoMaxKeyFrameIntervalKey: interval,
      ],
      AVVideoColorPropertiesKey: [
        AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
        AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
        AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
      ],
    ]
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
    input.expectsMediaDataInRealTime = false
    let adapter = AVAssetWriterInputPixelBufferAdaptor(
      assetWriterInput: input, sourcePixelBufferAttributes: nil)
    guard writer.canAdd(input) else {
      throw Problem.reason("This video format is unavailable. Try HD.")
    }
    writer.add(input)
    writer.shouldOptimizeForNetworkUse = true
    guard writer.startWriting() else {
      throw writer.error ?? Problem.reason("Unable to prepare the video. Try HD.")
    }
    writer.startSession(atSourceTime: .zero)
    var previews = 0
    for (index, work) in items.enumerated() {
      try Task.checkCancellation()
      let image: CGImage
      do {
        let bytes = try await Pictures.shared.bytes(work)
        try Task.checkCancellation()
        guard let cg = decode(bytes, width) else { throw Problem.reason("Unreadable artwork.") }
        image = cg
      } catch {
        try Task.checkCancellation()
        guard let thumb = try? await Pictures.shared.thumb(work, size: 1350) else {
          throw Problem.reason(
            "Couldn’t load “\(work.title)”. Check your connection or remove it from the queue.")
        }
        image = thumb
        previews += 1
      }
      let buffer = try frame(image, width: width, height: height)
      for second in 0..<interval {
        try Task.checkCancellation()
        var retries = 0
        while !input.isReadyForMoreMediaData {
          guard writer.status == .writing, retries < 3000 else {
            throw writer.error ?? Problem.reason("Encoder stalled. Try HD.")
          }
          try await Task.sleep(for: .milliseconds(10))
          retries += 1
        }
        let time = CMTime(value: Int64(index * interval + second), timescale: 1)
        guard adapter.append(buffer, withPresentationTime: time) else {
          throw writer.error ?? Problem.reason("Video encoding failed. Try HD.")
        }
      }
      await progress(index + 1)
    }
    let end = CMTime(value: Int64(items.count * interval), timescale: 1)
    writer.endSession(atSourceTime: end)
    input.markAsFinished()
    await writer.finishWriting()
    try Task.checkCancellation()
    guard writer.status == .completed else {
      throw writer.error ?? Problem.reason("Unable to finish the slideshow.")
    }
    completed = true
    return TVMovie(url: url, works: items, interval: interval, previewCount: previews)
  }
}
