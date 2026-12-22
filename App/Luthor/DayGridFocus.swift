import LuthorViewModels
import SwiftUI

extension DayGrid {
  /// Scrolls the grid to what matters: a minute it was asked to show, at the middle (the block made for an entry);
  /// else on today the time now, a little above the middle (the golden ratio of the height); on another day the day
  /// start, at the top.
  func focus(_ proxy: ScrollViewProxy) {
    guard !keeper.isZooming else { return }
    // The day and the request change together, so this runs twice: the request is scrolled to once, and the second
    // run leaves it alone instead of scrolling away to the time now.
    if let reveal = library.gridReveal {
      if reveal.token != shownRevealToken {
        shownRevealToken = reveal.token
        proxy.scrollTo(Self.revealAnchorID, anchor: .center)
      }
      return
    }
    if library.planDate == library.today {
      proxy.scrollTo(Self.nowAnchorID, anchor: UnitPoint(x: 0, y: DayGridLayout.nowAnchor))
    } else {
      proxy.scrollTo(library.plan.dayStart / 60, anchor: .top)
    }
  }

  static let revealAnchorID = "reveal"

  /// The line at the time now with its anchor (on today), and the anchor of the minute the grid was asked to show.
  @ViewBuilder
  func timeMarks(firstHour: Int) -> some View {
    if library.planDate == library.today {
      nowLine(firstHour: firstHour)
      nowAnchor(firstHour: firstHour)
    }
    if let reveal = library.gridReveal {
      revealAnchor(reveal.minute, firstHour: firstHour)
    }
  }

  /// A point, with no look, at the minute the grid was asked to show: what the scroll view brings to its middle.
  private func revealAnchor(_ minute: Int, firstHour: Int) -> some View {
    VStack(spacing: 0) {
      Spacer().frame(height: max(0, offset(minute, firstHour: firstHour)))
      Color.clear.frame(width: 1, height: 1).id(Self.revealAnchorID)
    }
    .allowsHitTesting(false)
  }

  /// A point, with no look, at the time now: what the scroll view brings to the golden ratio of its height.
  private func nowAnchor(firstHour: Int) -> some View {
    VStack(spacing: 0) {
      Spacer().frame(height: max(0, offset(library.minuteOfDay, firstHour: firstHour)))
      Color.clear.frame(width: 1, height: 1).id(Self.nowAnchorID)
    }
    .allowsHitTesting(false)
  }
}
