import AppKit
import LuthorViewModels
import SwiftUI

/// Keeps the middle of the day grid where it is while the zoom changes. SwiftUI keeps the scroll offset in
/// points, so after a zoom the same offset shows another time; this notes the hour in the middle of the
/// viewport before the zoom and scrolls it back to the middle once the grid has its new size.
@MainActor
final class GridScrollKeeper {
  private weak var scrollView: NSScrollView?
  private var frameObserver: NSObjectProtocol?
  /// The hour at the middle of the viewport, noted just before a zoom.
  private var centreHours: Double?
  /// Where to bring it back to: the new hour height and the height the grid's content will have.
  private var target: (hourHeight: Double, contentHeight: Double)?

  /// A zoom has been asked for and its scroll has not been put right yet.
  var isZooming: Bool { centreHours != nil }

  /// Notes the hour in the middle of the viewport; call it before the zoom changes.
  func noteCentre(hourHeight: Double) {
    guard let scrollView, scrollView.documentView?.isFlipped == true else { return }
    centreHours = DayGridLayout.centreHours(
      offset: scrollView.contentView.bounds.origin.y, viewport: scrollView.contentView.bounds.height,
      hourHeight: hourHeight, padding: DayGridLayout.verticalPadding)
  }

  /// Takes hold of the scroll view the grid is in (and again when the view is made anew).
  func attach(_ view: NSView) {
    guard let found = view.enclosingScrollView, found !== scrollView else { return }
    scrollView = found
    if let observer = frameObserver { NotificationCenter.default.removeObserver(observer) }
    guard let document = found.documentView else { return }
    document.postsFrameChangedNotifications = true
    frameObserver = NotificationCenter.default.addObserver(
      forName: NSView.frameDidChangeNotification, object: document, queue: .main
    ) { [weak self] _ in
      MainActor.assumeIsolated { self?.apply(waitingForSize: true) }
    }
    apply(waitingForSize: true)
  }

  /// The grid has a new zoom: scroll once it has the size that goes with it, or soon after in any case.
  func zoomed(hourHeight: Double, contentHeight: Double) {
    guard centreHours != nil else { return }
    target = (hourHeight, contentHeight)
    apply(waitingForSize: true)
    Task { @MainActor in
      try? await Task.sleep(for: .milliseconds(80))
      apply(waitingForSize: false)
    }
  }

  private func apply(waitingForSize: Bool) {
    guard let centre = centreHours, let target, let scrollView, let document = scrollView.documentView,
      document.isFlipped
    else { return }
    if waitingForSize && abs(document.frame.height - target.contentHeight) > 1 { return }
    let clip = scrollView.contentView
    let offset = DayGridLayout.offset(
      centreHours: centre, viewport: clip.bounds.height, hourHeight: target.hourHeight,
      padding: DayGridLayout.verticalPadding, contentHeight: Double(document.frame.height))
    clip.scroll(to: NSPoint(x: clip.bounds.origin.x, y: offset))
    scrollView.reflectScrolledClipView(clip)
    centreHours = nil
    self.target = nil
  }
}

/// Hands the scroll view it is inside to a `GridScrollKeeper`.
struct GridScrollFinder: NSViewRepresentable {
  let keeper: GridScrollKeeper

  func makeNSView(context: Context) -> NSView {
    let view = NSView()
    Task { @MainActor in keeper.attach(view) }
    return view
  }

  func updateNSView(_ view: NSView, context: Context) {
    Task { @MainActor in keeper.attach(view) }
  }
}

extension View {
  /// Keeps the middle of the grid in place when `hourHeight` changes: its content is `contentHeight` tall after.
  func keepingCentre(_ keeper: GridScrollKeeper, hourHeight: CGFloat, contentHeight: CGFloat) -> some View {
    background(GridScrollFinder(keeper: keeper))
      .onChange(of: hourHeight) {
        keeper.zoomed(hourHeight: Double(hourHeight), contentHeight: Double(contentHeight))
      }
  }
}
