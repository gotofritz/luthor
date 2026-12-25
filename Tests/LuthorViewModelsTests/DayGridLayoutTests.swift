import LuthorViewModels
import Testing

@Suite("When the hour grid of a day is laid out")
struct DayGridLayoutTests {
  // The minutes of 24:00, 28:00 and 24:30, written out: sums here are too slow for the compiler to type-check.
  @Test(
    "it runs to the end of the day, however empty it is",
    arguments: [(1440, 24), (1680, 28), (1470, 25)])
  func endsWithTheDay(limit: Int, hour: Int) {
    #expect(DayGridLayout.lastHour(dayLimit: limit) == hour)
  }

  @Test("it has 32 points of room above and below")
  func padding() {
    #expect(DayGridLayout.verticalPadding == 32)
  }

  @Test("the now line is brought to the golden ratio of the viewport, just above its middle")
  func nowLineProportion() {
    #expect(abs(DayGridLayout.nowAnchor - 0.381966) < 0.00001)
    #expect(DayGridLayout.nowAnchor < 0.5)
  }
}

@Suite("When the hour grid is zoomed")
struct DayZoomTests {
  @Test("it starts at the same height as before")
  func startsAtEightyFour() {
    #expect(DayZoom().hourHeight == 84)
  }

  @Test("zooming in twice more than before reaches 240 points to the hour")
  func zoomsInFurther() {
    var zoom = DayZoom()
    while zoom.canZoomIn { zoom.zoomIn() }
    #expect(zoom.hourHeight == 240)
  }

  @Test("zooming out stops at 24 points to the hour")
  func zoomsOutToTheOldLimit() {
    var zoom = DayZoom()
    while zoom.canZoomOut { zoom.zoomOut() }
    #expect(zoom.hourHeight == 24)
  }

  @Test("each step is taller than the one before")
  func increasing() {
    var zoom = DayZoom()
    while zoom.canZoomOut { zoom.zoomOut() }
    var heights = [zoom.hourHeight]
    while zoom.canZoomIn {
      zoom.zoomIn()
      heights.append(zoom.hourHeight)
    }
    #expect(heights == heights.sorted())
    #expect(heights.count == 7)
  }
}

@Suite("When the hour grid is zoomed with the view scrolled")
struct DayGridZoomScrollTests {
  private let pad = DayGridLayout.verticalPadding

  @Test("the centre of the viewport is the hour of the grid under it, padding left out")
  func centreHour() {
    // 84 pt an hour; scrolled 500 down a viewport 400 tall: the middle is 700 down the content.
    let centre = DayGridLayout.centreHours(offset: 500, viewport: 400, hourHeight: 84, padding: pad)
    #expect(abs(centre - (700 - 32) / 84) < 0.0001)
  }

  @Test(
    "the same hour is in the middle after zooming",
    arguments: [(84.0, 120.0), (84.0, 56.0), (24.0, 240.0), (240.0, 24.0)])
  func sameCentreAfterZoom(before: Double, after zoomed: Double) {
    let centre = DayGridLayout.centreHours(offset: 900, viewport: 500, hourHeight: before, padding: pad)
    let content = 28 * zoomed + 2 * pad
    let offset = DayGridLayout.offset(
      centreHours: centre, viewport: 500, hourHeight: zoomed, padding: pad, contentHeight: content)
    let afterCentre = DayGridLayout.centreHours(offset: offset, viewport: 500, hourHeight: zoomed, padding: pad)
    #expect(abs(afterCentre - centre) < 0.0001 || offset == 0 || offset == content - 500)
  }

  @Test("zooming in on the middle of a long day moves the offset so that hour stays in the middle")
  func zoomInMovesOffset() {
    let offset = DayGridLayout.offset(
      centreHours: 10, viewport: 500, hourHeight: 168, padding: pad, contentHeight: 28 * 168 + 2 * pad)
    #expect(offset == 10 * 168 + 32 - 250)
  }

  @Test("it never scrolls before the top or past the end")
  func clamps() {
    let content = 28 * 24.0 + 2 * pad
    #expect(
      DayGridLayout.offset(centreHours: 0, viewport: 500, hourHeight: 24, padding: pad, contentHeight: content) == 0)
    #expect(
      DayGridLayout.offset(centreHours: 28, viewport: 500, hourHeight: 24, padding: pad, contentHeight: content)
        == content - 500)
  }

  @Test("a grid shorter than the viewport stays at the top")
  func shortGrid() {
    #expect(DayGridLayout.offset(centreHours: 3, viewport: 900, hourHeight: 24, padding: pad, contentHeight: 600) == 0)
  }
}
