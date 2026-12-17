import LuthorViewModels
import Testing

@Suite("When the hour grid of a day is laid out")
struct DayGridLayoutTests {
  @Test(
    "it runs to the end of the day, however empty it is",
    arguments: [(24 * 60, 24), (24 * 60 + 240, 28), (24 * 60 + 30, 25)])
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
