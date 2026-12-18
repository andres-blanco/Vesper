import QuartzCore
import SwiftUI

final class PaintingTiles: CATiledLayer {
  var art: CGImage?
  override class func fadeDuration() -> CFTimeInterval { 0 }
  override func draw(in ctx: CGContext) {
    guard let art else { return }
    let r = ctx.boundingBoxOfClipPath.integral.intersection(bounds)
    if let tile = art.cropping(
      to: CGRect(x: r.minX, y: bounds.height - r.maxY, width: r.width, height: r.height))
    {
      ctx.interpolationQuality = .high
      ctx.draw(tile, in: r)
    }
  }
}
/// Zoom is relative to the fitted artwork. A view point can cover several backing pixels.
struct PaintingScale {
  let native: CGSize
  let nativeZoom: CGFloat
  static let upperRatio: CGFloat = 4
  var maximum: CGFloat { nativeZoom * Self.upperRatio }

  init(pixels: CGSize, viewport: CGSize, backing: CGFloat) {
    native = CGSize(width: pixels.width / backing, height: pixels.height / backing)
    guard viewport.width > 0, viewport.height > 0 else {
      nativeZoom = 1
      return
    }
    nativeZoom = max(1, native.width / viewport.width, native.height / viewport.height)
  }

  func size(at zoom: CGFloat) -> CGSize {
    let ratio = min(Self.upperRatio, max(1, zoom) / nativeZoom)
    return CGSize(width: native.width * ratio, height: native.height * ratio)
  }

  /// Inward input is linear up to 2.5×, then eases to a finite stop. Inverting the
  /// curve first keeps the same gesture consistent across different event rates.
  func magnified(from zoom: CGFloat, factor: CGFloat) -> CGFloat {
    guard factor > 1 else { return max(1, zoom * factor) }
    guard zoom < maximum else { return maximum }
    let knee: CGFloat = 2.5
    let span = Self.upperRatio - knee
    let ratio = zoom / nativeZoom
    if ratio * factor <= knee { return zoom * factor }
    let length = 2 * span / knee
    let start =
      ratio <= knee
      ? log(ratio / knee)
      : length * (1 - sqrt(max(0, (Self.upperRatio - ratio) / span)))
    let progress = min(1, max(0, (start + log(factor)) / length))
    let remaining = 1 - progress
    return nativeZoom * (Self.upperRatio - span * remaining * remaining)
  }
}

struct ZoomStatus: Equatable {
  var percent = 100
  var atNative = false
  var atFit = true
  var atLimit = false
  var enlargement: Int = 0

  var label: String {
    if atNative { return "1:1" }
    if enlargement > 0 { return String(format: "%.2f×", Double(enlargement) / 100) }
    return "\(percent)%"
  }
}

@MainActor final class Lens: ObservableObject {
  weak var canvas: PaintingView?
  @Published var status = ZoomStatus()
  var percent: Int { status.percent }
  @Published var pixels = ""
  @Published var error = ""
  @Published var loading = true
  @Published var selecting = false
  @Published var region: CGRect?
  var image: CGImage? { canvas?.image }
  var last: [String: CGRect] = [:]
  func focus(_ point: CGPoint) {
    canvas?.focus(CGRect(x: point.x - 0.12, y: point.y - 0.12, width: 0.24, height: 0.24))
  }
  func fit() { canvas?.reset() }
  func zoom(_ f: CGFloat) { canvas?.step(f) }
  func nativeSize() { canvas?.nativeSize() }
  func pick() {
    if region != nil {
      region = nil
      canvas?.mark.isHidden = true
    } else {
      selecting.toggle()
      canvas?.window?.invalidateCursorRects(for: canvas!)
    }
  }
}
@MainActor final class PaintingView: NSView {
  let lens: Lens
  var image: CGImage?
  var painting = CALayer()
  private let refinement = DetailLayer()
  let mark = CALayer()
  var zoom: CGFloat = 1
  var offset = CGPoint.zero
  var start: CGPoint?
  var click: CGPoint?
  var work: Work?
  private var lastRenderedSize = CGSize.zero
  private var queuedFocus: CGRect?
  private var isPreview = false
  private var pendingStatus: ZoomStatus?
  var job: Task<Void, Never>?
  var onNext: (Int) -> Void = { _ in }
  var onDetail: () -> Void = {}
  var onClick: () -> Void = {}
  var center: CGPoint { .init(x: bounds.midX, y: bounds.midY) }
  var scale: PaintingScale {
    PaintingScale(
      pixels: painting.bounds.size, viewport: bounds.size,
      backing: window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 1)
  }
  var base: CGSize { scale.size(at: 1) }
  var frameOfArt: CGRect {
    let geometry = scale
    let size = geometry.size(at: zoom)
    var origin = CGPoint(
      x: bounds.midX - size.width / 2 + offset.x,
      y: bounds.midY - size.height / 2 + offset.y)
    // Fractional origins would blend neighboring pixels even at exactly 1:1.
    if zoom == geometry.nativeZoom, window != nil {
      let point = convertToBacking(origin)
      origin = convertFromBacking(CGPoint(x: point.x.rounded(), y: point.y.rounded()))
    }
    return CGRect(origin: origin, size: size)
  }
  init(_ lens: Lens) {
    self.lens = lens
    super.init(frame: .zero)
    wantsLayer = true
    layer?.masksToBounds = true
    mark.borderWidth = 2
    mark.borderColor = NSColor.white.cgColor
    mark.backgroundColor = NSColor.white.withAlphaComponent(0.1).cgColor
    mark.isHidden = true
    mark.zPosition = 2
    layer?.addSublayer(mark)
    lens.canvas = self
  }
  required init?(coder: NSCoder) { fatalError() }
  override var acceptsFirstResponder: Bool { true }
  override func resetCursorRects() {
    addCursorRect(bounds, cursor: lens.selecting ? .crosshair : zoom > 1 ? .openHand : .arrow)
  }
  func load(_ w: Work) {
    job?.cancel()
    if let old = work, image != nil { lens.last[old.id] = rememberedView }
    work = w
    queuedFocus = lens.last[w.id]
    lastRenderedSize = .zero
    pendingStatus = nil
    image = nil
    refinement.clear()
    painting.removeFromSuperlayer()
    zoom = 1
    offset = .zero
    mark.isHidden = true
    job = Task { [weak self] in
      guard let self else { return }
      lens.loading = true
      lens.error = ""
      lens.pixels = ""
      lens.status = ZoomStatus()
      lens.region = nil
      lens.selecting = false
      if let preview = try? await Pictures.shared.thumb(w, size: 1350), !Task.isCancelled {
        show(preview, preview: true)
      }
      do {
        let full = try await Pictures.shared.original(w)
        guard !Task.isCancelled else { return }
        show(full)
        lens.pixels = "\(full.width) × \(full.height)"
      } catch {
        guard !Task.isCancelled else { return }
        lens.error = image == nil ? "Image unavailable" : "Preview only"
      }
      lens.loading = false
    }
  }
  func show(_ im: CGImage, preview: Bool = false) {
    if isPreview, !preview, queuedFocus == nil, zoom > 1, image != nil {
      let rect = visible
      if rect.width < 1 || rect.height < 1 { queuedFocus = rect }
    }
    isPreview = preview
    image = im
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    refinement.clear()
    painting.removeFromSuperlayer()
    if max(im.width, im.height) > 8192 {
      let tiles = PaintingTiles()
      tiles.art = im
      tiles.tileSize = CGSize(width: 1024, height: 1024)
      tiles.levelsOfDetail = 6
      tiles.levelsOfDetailBias = 0
      painting = tiles
      tiles.setNeedsDisplay()
    } else {
      painting = CALayer()
      painting.contents = im
      painting.minificationFilter = .trilinear
    }
    painting.magnificationFilter = .linear
    painting.contentsScale = 1
    painting.bounds = CGRect(x: 0, y: 0, width: im.width, height: im.height)
    layer?.addSublayer(painting)
    relayout()
    CATransaction.commit()
  }
  override func layout() {
    super.layout()
    relayout()
  }
  override func viewDidChangeBackingProperties() {
    super.viewDidChangeBackingProperties()
    relayout()
  }
  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    relayout()
  }
  private func relayout() {
    guard image != nil, bounds.width > 0, bounds.height > 0 else { return }
    if let r = queuedFocus {
      focus(r, false)
      return
    }
    // Keep the same part of the picture centered across display and window changes.
    let next = scale.size(at: zoom)
    if lastRenderedSize.width > 0, lastRenderedSize.height > 0 {
      offset.x *= next.width / lastRenderedSize.width
      offset.y *= next.height / lastRenderedSize.height
    }
    render()
  }
  func render(_ animate: Bool = false) {
    guard let image, bounds.width > 0, bounds.height > 0 else { return }
    let geometry = scale
    zoom = min(geometry.maximum, max(1, zoom))
    lastRenderedSize = geometry.size(at: zoom)
    let x = max(0, (lastRenderedSize.width - bounds.width) / 2)
    let y = max(0, (lastRenderedSize.height - bounds.height) / 2)
    offset.x = max(-x, min(x, offset.x))
    offset.y = max(-y, min(y, offset.y))
    CATransaction.begin()
    CATransaction.setDisableActions(!animate)
    CATransaction.setAnimationDuration(0.28)
    CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeInEaseOut))
    if !animate { painting.removeAllAnimations() }
    let r = frameOfArt
    painting.position = CGPoint(x: r.midX, y: r.midY)
    painting.setAffineTransform(
      CGAffineTransform(
        scaleX: r.width / painting.bounds.width, y: r.height / painting.bounds.height))
    if let roi = lens.region {
      mark.frame = CGRect(
        x: r.minX + roi.minX * r.width, y: r.minY + (1 - roi.maxY) * r.height,
        width: roi.width * r.width, height: roi.height * r.height)
    }
    CATransaction.commit()
    let ratio = zoom / geometry.nativeZoom
    refinement.update(
      image: image, painting: painting, visible: visible, ratio: ratio, animated: animate)
    let status = ZoomStatus(
      percent: Int((zoom * 100).rounded()),
      atNative: zoom == geometry.nativeZoom, atFit: zoom == 1,
      atLimit: zoom == geometry.maximum,
      enlargement: ratio > 1 ? Int((ratio * 100).rounded()) : 0)
    guard status != (pendingStatus ?? lens.status) else { return }
    // Defer publication out of AppKit layout and coalesce rapid trackpad events.
    if pendingStatus == nil {
      DispatchQueue.main.async { [weak self] in
        guard let self, let final = self.pendingStatus, self.lens.canvas === self else { return }
        self.pendingStatus = nil
        self.lens.status = final
        self.window?.invalidateCursorRects(for: self)
      }
    }
    pendingStatus = status
  }
  func normalized(_ rect: CGRect) -> CGRect {
    let r = frameOfArt
    let a = rect.intersection(r)
    guard !a.isNull, r.width > 0, r.height > 0 else {
      return CGRect(x: 0, y: 0, width: 1, height: 1)
    }
    return CGRect(
      x: (a.minX - r.minX) / r.width, y: (r.maxY - a.maxY) / r.height, width: a.width / r.width,
      height: a.height / r.height)
  }
  var visible: CGRect { normalized(bounds) }
  var rememberedView: CGRect { queuedFocus ?? visible }
  func focus(_ r: CGRect, _ animate: Bool = true) {
    guard base.width > 0, r.width > 0, r.height > 0 else { return }
    // A saved detail can be smaller than a preview pixel. Revisit it on full decode.
    queuedFocus = isPreview ? r : nil
    zoom = min(
      scale.maximum,
      max(1, min(bounds.width / (r.width * base.width), bounds.height / (r.height * base.height))))
    offset = CGPoint(x: (0.5 - r.midX) * base.width * zoom, y: (r.midY - 0.5) * base.height * zoom)
    render(animate)
    window?.invalidateCursorRects(for: self)
  }
  func stopRefinement() { refinement.clear() }
  func reset() {
    queuedFocus = nil
    zoom = 1
    offset = .zero
    render(true)
    window?.invalidateCursorRects(for: self)
  }
  func nativeSize() {
    zoomTo(scale.nativeZoom, center, true)
  }

  // Buttons offer an exact 1:1 step. Continuous gestures glide straight through.
  func step(_ factor: CGFloat) {
    let geometry = scale
    let next = geometry.magnified(from: zoom, factor: factor)
    let crossesNative = (zoom - geometry.nativeZoom) * (next - geometry.nativeZoom) < 0
    zoomTo(crossesNative ? geometry.nativeZoom : next, center, true)
  }

  func magnify(_ f: CGFloat, _ p: CGPoint, _ animate: Bool = true) {
    zoomTo(scale.magnified(from: zoom, factor: f), p, animate)
  }
  private func zoomTo(_ target: CGFloat, _ p: CGPoint, _ animate: Bool) {
    guard image != nil else { return }
    let last = zoom
    zoom = target
    guard zoom != last else { return }
    queuedFocus = nil
    let a = zoom / last
    offset.x = offset.x * a + (p.x - center.x) * (1 - a)
    offset.y = offset.y * a + (p.y - center.y) * (1 - a)
    render(animate)
    if (zoom == 1) != (last == 1) { window?.invalidateCursorRects(for: self) }
  }
  override func magnify(with e: NSEvent) {
    magnify(1 + e.magnification, convert(e.locationInWindow, from: nil), false)
  }
  override func smartMagnify(with e: NSEvent) {
    if zoom > 1 { reset() } else { magnify(3, convert(e.locationInWindow, from: nil)) }
  }
  var swipe: CGFloat = 0
  var fired = false
  override func scrollWheel(with e: NSEvent) {
    if !e.hasPreciseScrollingDeltas || e.modifierFlags.contains(.command) {
      magnify(
        exp(e.scrollingDeltaY * (e.hasPreciseScrollingDeltas ? 0.009 : 0.12)),
        convert(e.locationInWindow, from: nil), false)
    } else if zoom > 1 {
      queuedFocus = nil
      offset.x += e.scrollingDeltaX
      offset.y -= e.scrollingDeltaY
      render()
    } else if e.momentumPhase.isEmpty {
      if e.phase.contains(.began) {
        swipe = 0
        fired = false
      }
      swipe += e.scrollingDeltaX
      if abs(swipe) > 65 && !fired {
        fired = true
        onNext(swipe < 0 ? 1 : -1)
      }
    }
  }
  override func swipe(with e: NSEvent) { if e.deltaX != 0 { onNext(e.deltaX < 0 ? 1 : -1) } }
  override func mouseDown(with e: NSEvent) {
    window?.makeFirstResponder(self)
    let p = convert(e.locationInWindow, from: nil)
    if lens.selecting || e.modifierFlags.contains(.shift) {
      guard frameOfArt.contains(p) else { return }
      start = p
      mark.isHidden = false
      mark.frame = .zero
    } else if e.clickCount == 2 {
      smartMagnify(with: e)
    } else {
      click = p
      if zoom > 1 { NSCursor.closedHand.set() }
    }
  }
  override func mouseDragged(with e: NSEvent) {
    if let s = start {
      let p = convert(e.locationInWindow, from: nil)
      CATransaction.begin()
      CATransaction.setDisableActions(true)
      mark.frame = CGRect(
        x: min(s.x, p.x), y: min(s.y, p.y), width: abs(s.x - p.x), height: abs(s.y - p.y)
      ).intersection(frameOfArt)
      CATransaction.commit()
    } else {
      queuedFocus = nil
      offset.x += e.deltaX
      offset.y -= e.deltaY
      render()
    }
  }
  override func mouseUp(with e: NSEvent) {
    if start != nil {
      start = nil
      lens.selecting = false
      if mark.frame.width > 8, mark.frame.height > 8 {
        lens.region = normalized(mark.frame)
        onDetail()
      } else {
        mark.isHidden = true
        lens.region = nil
      }
      window?.invalidateCursorRects(for: self)
    } else if let c = click {
      let p = convert(e.locationInWindow, from: nil)
      if hypot(c.x - p.x, c.y - p.y) < 3 { onClick() }
    }
    click = nil
    window?.invalidateCursorRects(for: self)
  }
}
struct CanvasHost: NSViewRepresentable {
  let w: Work
  @ObservedObject var lens: Lens
  let next: (Int) -> Void
  let detail: () -> Void
  let click: () -> Void
  func makeNSView(context: Context) -> PaintingView { PaintingView(lens) }
  func updateNSView(_ v: PaintingView, context: Context) {
    v.onNext = next
    v.onDetail = detail
    v.onClick = click
    if v.work?.imageCacheKey != w.imageCacheKey { v.load(w) }
  }
  static func dismantleNSView(_ v: PaintingView, coordinator: ()) {
    v.job?.cancel()
    v.stopRefinement()
    if let w = v.work, v.image != nil { v.lens.last[w.id] = v.rememberedView }
  }
}
