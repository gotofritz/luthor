import SwiftUI

/// How tall the block of a stretch of `minutes` is: its share of the grid, but never so short that its line of text
/// does not fit. The shortest blocks use a smaller font and no padding (see `compactBlock`), so they stay within
/// their place rather than overlap the next.
func blockHeight(minutes: Int, hourHeight: CGFloat) -> CGFloat {
  max(CGFloat(minutes) * hourHeight / 60 - 2, 14)
}

extension View {
  /// Fits a block's one line into a short block: a smaller font, and no padding above and below.
  func compactBlock(_ height: CGFloat) -> some View {
    font(height < 24 ? .caption2 : .body)
      .padding(.vertical, height < 24 ? 0 : 3)
  }
}

/// A small label over a block while it is dragged, saying where it would land: a tooltip cannot follow a drag,
/// so the block carries its own.
private struct DragTipLabel: ViewModifier {
  let text: String?

  func body(content: Content) -> some View {
    content.overlay(alignment: .topLeading) {
      if let text {
        Text(text)
          .font(.caption.monospacedDigit())
          .lineLimit(1)
          .fixedSize()
          .padding(.horizontal, 6)
          .padding(.vertical, 2)
          .background(.regularMaterial, in: .capsule)
          .overlay(Capsule().stroke(Color.secondary.opacity(0.4)))
          .offset(y: -22)
          .allowsHitTesting(false)
      }
    }
  }
}

extension View {
  /// Shows `text` above the block while it is dragged; nothing when it is `nil`.
  func dragTipLabel(_ text: String?) -> some View {
    modifier(DragTipLabel(text: text))
  }
}
