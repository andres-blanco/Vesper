import SwiftUI

/// The sunset and the V share a curved horizon. The Dock artwork in
/// Tools/RenderIcon.swift uses these same paths, in an 82 × 72 drawing.
struct VesperMark: Shape {
  static let sunset = Path { p in
    p.move(to: CGPoint(x: 13.2, y: 24.8))
    p.addCurve(
      to: CGPoint(x: 41, y: 0), control1: CGPoint(x: 14.8, y: 10.7),
      control2: CGPoint(x: 26.6, y: 0))
    p.addCurve(
      to: CGPoint(x: 68.8, y: 24.8), control1: CGPoint(x: 55.4, y: 0),
      control2: CGPoint(x: 67.2, y: 10.7))
    p.addCurve(
      to: CGPoint(x: 41, y: 47), control1: CGPoint(x: 58.7, y: 29),
      control2: CGPoint(x: 47.8, y: 36.1))
    p.addCurve(
      to: CGPoint(x: 13.2, y: 24.8), control1: CGPoint(x: 34.2, y: 36.1),
      control2: CGPoint(x: 23.3, y: 29))
    p.closeSubpath()
  }

  static let valley = Path { p in
    p.move(to: CGPoint(x: 0, y: 27))
    p.addCurve(
      to: CGPoint(x: 41, y: 53), control1: CGPoint(x: 12, y: 29),
      control2: CGPoint(x: 31, y: 37))
    p.addCurve(
      to: CGPoint(x: 82, y: 27), control1: CGPoint(x: 51, y: 37),
      control2: CGPoint(x: 70, y: 29))
    p.addLine(to: CGPoint(x: 41, y: 72))
    p.closeSubpath()
  }

  func path(in rect: CGRect) -> Path {
    let scale = min(rect.width / 82, rect.height / 72)
    let transform = CGAffineTransform(
      translationX: rect.midX - 41 * scale, y: rect.midY - 36 * scale
    ).scaledBy(x: scale, y: scale)
    var mark = Self.sunset
    mark.addPath(Self.valley)
    return mark.applying(transform)
  }
}
