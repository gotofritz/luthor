import AppKit
import LuthorViewModels
import SwiftUI

/// Keeps the middle of the day grid where it is while the zoom changes. SwiftUI keeps the scroll offset in
/// points, so after a zoom the same offset shows another time; this notes the hour in the middle of the
/// viewport before the zoom and scrolls it back to the middle once the grid has its new size. Where the grid
/// starts and how much of it shows are measured from the views, not worked out from the padding.
@MainActor
final class GridScrollKeeper {
  private weak var gridView: NSView?
  private var frameObserver: NSObjectProtocol?
  /// The hour at the middle of the viewport, noted just before a zoom.
  private var centreHours: Double?
  /// The hour height after the zoom, while the grid settles into it.
  private var hourHeight: Double?

  /// A zoom has been asked for and the grid has not settled yet.
  var isZooming: Bool { centreHours != nil }

  private var scrollView: NSScrollView? { gridView?.enclosingScrollView }

  /// Where the grid starts in the scrolled content, in points: its own top, the padding included.
  private func gridTop(in document: NSView) -> Double? {
    guard let gridView else { return nil }
    return Double(document.convert(gridView.bounds, from: gridView).minY)
  }

  /// Notes the hour in the middle of the viewport; call it before the zoom changes.
  func noteCentre(hourHeight: Double) {
    guard let scrollView, let document = scrollView.documentView, document.isFlipped,
      let top = gridTop(in: document)
    else { return }
    let visible = scrollView.documentVisibleRect
    centreHours = DayGridLayout.centreHours(
      offset: Double(visible.minY), viewport: Double(visible.height), hourHeight: hourHeight, padding: top)
  }

  /// Takes hold of the grid, and the scroll view it is in (again when the view is made anew).
  func attach(_ view: NSView) {
    guard view !== gridView else { return }
    gridView = view
    if let observer = frameObserver { NotificationCenter.default.removeObserver(observer) }
    frameObserver = nil
    guard let document = scrollView?.documentView else { return }
    document.postsFrameChangedNotifications = true
    frameObserver = NotificationCenter.default.addObserver(
      forName: NSView.frameDidChangeNotification, object: document, queue: .main
    ) { [weak self] _ in
      MainActor.assumeIsolated { self?.apply() }
    }
    apply()
  }

  /// The grid has a new zoom. It is put right as soon as the grid has changed size, and again whenever it
  /// changes while it settles, for a moment.
  func zoomed(hourHeight: Double) {
    guard centreHours != nil else { return }
    self.hourHeight = hourHeight
    apply()
    Task { @MainActor in
      try? await Task.sleep(for: .milliseconds(80))
      apply()
      try? await Task.sleep(for: .milliseconds(220))
      centreHours = nil
      self.hourHeight = nil
    }
  }

  private func apply() {
    guard let centre = centreHours, let hourHeight, let scrollView, let document = scrollView.documentView,
      document.isFlipped, let top = gridTop(in: document)
    else { return }
    let clip = scrollView.contentView
    let visible = scrollView.documentVisibleRect
    let wanted = DayGridLayout.offset(
      centreHours: centre, viewport: Double(visible.height), hourHeight: hourHeight, padding: top,
      contentHeight: Double(document.frame.height))
    guard abs(wanted - Double(visible.minY)) > 0.5 else { return }
    clip.scroll(to: NSPoint(x: clip.bounds.origin.x, y: clip.bounds.origin.y + CGFloat(wanted) - visible.minY))
    scrollView.reflectScrolledClipView(clip)
  }
}

/// Hands the view behind the grid, and so the scroll view it is inside, to a `GridScrollKeeper`.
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
  /// Keeps the middle of the grid in place when `hourHeight` changes. Put it on the grid itself, inside its padding.
  func keepingCentre(_ keeper: GridScrollKeeper, hourHeight: CGFloat) -> some View {
    background(GridScrollFinder(keeper: keeper))
      .onChange(of: hourHeight) { keeper.zoomed(hourHeight: Double(hourHeight)) }
  }
}
