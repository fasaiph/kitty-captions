/*
 * Captions — pastel "kitty diary" design system.
 *
 * Soft cream backdrop with blurred pink/blue/yellow blobs, New York serif type,
 * rounded white cards, gentle pink primary buttons. Shared building blocks used
 * across every screen.
 */

import SwiftUI

// MARK: - Palette

extension Color {
  static let catCream      = Color(red: 1.00, green: 0.97, blue: 0.98)
  static let catPink       = Color(red: 0.95, green: 0.62, blue: 0.74)
  static let catPinkDeep   = Color(red: 0.86, green: 0.46, blue: 0.62)
  static let catPinkSoft   = Color(red: 0.99, green: 0.86, blue: 0.91)
  static let catBlue       = Color(red: 0.66, green: 0.80, blue: 0.92)
  static let catBlueSoft   = Color(red: 0.85, green: 0.92, blue: 0.98)
  static let catYellow     = Color(red: 0.98, green: 0.88, blue: 0.58)
  static let catYellowSoft = Color(red: 0.99, green: 0.96, blue: 0.82)
  static let catInk        = Color(red: 0.42, green: 0.31, blue: 0.39)
  static let catInkSoft    = Color(red: 0.58, green: 0.49, blue: 0.55)
}

// MARK: - Type

extension Font {
  /// New York serif at the given size/weight.
  static func catSerif(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
    .system(size: size, weight: weight, design: .serif)
  }
}

// MARK: - Backdrop

/// Cream background with soft blurred pastel blobs.
struct CatBackground: View {
  var body: some View {
    ZStack {
      Color.catCream.ignoresSafeArea()
      GeometryReader { geo in
        let w = geo.size.width
        let h = geo.size.height
        ZStack {
          blob(.catPinkSoft, size: w * 0.95, x: -w * 0.30, y: -h * 0.22)
          blob(.catBlueSoft, size: w * 0.85, x: w * 0.38, y: h * 0.08)
          blob(.catYellowSoft, size: w * 0.70, x: -w * 0.18, y: h * 0.44)
        }
      }
      .ignoresSafeArea()
    }
  }

  private func blob(_ color: Color, size: CGFloat, x: CGFloat, y: CGFloat) -> some View {
    Circle()
      .fill(color)
      .frame(width: size, height: size)
      .blur(radius: 85)
      .offset(x: x, y: y)
  }
}

// MARK: - Buttons

struct CatButton: View {
  enum Kind { case primary, secondary }

  let title: String
  var systemImage: String?
  var kind: Kind = .primary
  var isDisabled: Bool = false
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      HStack(spacing: 8) {
        if let systemImage {
          Image(systemName: systemImage)
        }
        Text(title)
      }
      .font(.catSerif(18, .semibold))
      .foregroundStyle(kind == .primary ? .white : Color.catInk)
      .frame(maxWidth: .infinity)
      .frame(height: 56)
      .background(background)
      .clipShape(Capsule())
      .overlay(
        Capsule().stroke(kind == .secondary ? Color.catPink.opacity(0.45) : .clear, lineWidth: 1.5)
      )
      .shadow(color: Color.catPink.opacity(kind == .primary ? 0.35 : 0.10), radius: 12, y: 6)
    }
    .buttonStyle(.plain)
    .disabled(isDisabled)
    .opacity(isDisabled ? 0.5 : 1)
  }

  @ViewBuilder private var background: some View {
    switch kind {
    case .primary:
      LinearGradient(
        colors: [Color.catPink, Color.catPinkDeep],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
      )
    case .secondary:
      Color.white
    }
  }
}

// MARK: - Cards

struct CatCardModifier: ViewModifier {
  func body(content: Content) -> some View {
    content
      .background(.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
      .shadow(color: Color.catInk.opacity(0.08), radius: 16, y: 8)
  }
}

extension View {
  /// White rounded card with a soft shadow.
  func catCard() -> some View { modifier(CatCardModifier()) }
}

// MARK: - Match sensitivity control (shared by Settings + Debugger)

struct ThresholdControl: View {
  @Bindable var engine: CaptionEngine
  var showLiveDistance: Bool = true

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        Text("Match sensitivity")
          .font(.catSerif(15, .semibold))
          .foregroundStyle(Color.catInk)
        Spacer()
        Text(String(format: "%.2f", engine.matchThreshold))
          .font(.catSerif(15, .semibold).monospacedDigit())
          .foregroundStyle(Color.catPinkDeep)
      }

      Slider(value: $engine.matchThreshold, in: 0...1)
        .tint(Color.catPink)

      if showLiveDistance {
        HStack {
          Text(engine.bestCaption.map { "Closest: \($0)" } ?? "Closest: —")
            .lineLimit(1)
          Spacer()
          Text(engine.currentDistance.map { String(format: "dist %.2f", $0) } ?? "dist —")
            .monospacedDigit()
        }
        .font(.catSerif(12))
        .foregroundStyle(Color.catInkSoft)

        HStack {
          Text("Matched frames")
          Spacer()
          Text("\(engine.consecutiveMatches)/\(engine.requiredConsecutiveMatches)")
            .monospacedDigit()
            .foregroundStyle(engine.consecutiveMatches >= engine.requiredConsecutiveMatches ? Color.catPinkDeep : Color.catInkSoft)
        }
        .font(.catSerif(12))
        .foregroundStyle(Color.catInkSoft)
      }

      Text("Lower = stricter. A caption shows when the closest saved photo is within this distance.")
        .font(.catSerif(11))
        .foregroundStyle(Color.catInkSoft.opacity(0.85))
    }
  }
}
