/// How the hour grid of a day is laid out: where it ends, how much room it has and where the view scrolls to.
public enum DayGridLayout {
  /// Room above the first hour and below the last, in points, so the grid has space to breathe.
  public static let verticalPadding = 32.0

  /// Where the now line is brought to when the grid is focused on today, as a fraction of the viewport from its
  /// top: the golden ratio, `1 / φ²` (about 0.382), just above the middle.
  public static let nowAnchor = (3 - 5.0.squareRoot()) / 2

  /// The hour the grid ends at, whatever the day holds: the end of the day, as the settings say (`dayLimit`,
  /// minutes after midnight), rounded up to a whole hour.
  public static func lastHour(dayLimit: Int) -> Int {
    (dayLimit + 59) / 60
  }

  /// The hour of the grid, counted from its first hour, that is in the middle of a viewport `viewport` tall
  /// scrolled `offset` down. It does not depend on the zoom, so it can be kept across one.
  public static func centreHours(offset: Double, viewport: Double, hourHeight: Double, padding: Double) -> Double {
    (offset + viewport / 2 - padding) / hourHeight
  }

  /// How far to scroll to bring `centreHours` back to the middle of the viewport at another zoom, held to
  /// the ends of the content.
  public static func offset(
    centreHours: Double, viewport: Double, hourHeight: Double, padding: Double, contentHeight: Double
  ) -> Double {
    min(max(centreHours * hourHeight + padding - viewport / 2, 0), max(contentHeight - viewport, 0))
  }
}

/// How tall an hour of the grid is: a few steps to zoom between.
public struct DayZoom {
  private static let heights: [Double] = [24, 36, 56, 84, 120, 168, 240]
  private var step = 3

  public init() {}

  public var hourHeight: Double { Self.heights[step] }
  public var canZoomIn: Bool { step < Self.heights.count - 1 }
  public var canZoomOut: Bool { step > 0 }

  public mutating func zoomIn() {
    if canZoomIn { step += 1 }
  }

  public mutating func zoomOut() {
    if canZoomOut { step -= 1 }
  }
}
