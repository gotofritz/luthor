import LuthorDomain
import LuthorTestSupport
import LuthorViewModels
import Testing

@MainActor
@Suite("Given tips in the header, shared by two Macs")
struct TipFlowTests {
  @Test(
    "a new Mac shows the tip that says where tips are edited, and clicking it hides it for the day on both",
    .scenario("tips", "The welcome tip dismissed everywhere"))
  func theWelcomeTipIsDismissedEverywhere() throws {
    let dropbox = try TemporaryDirectory()
    defer { dropbox.remove() }
    let desk = launchApp(sharing: dropbox.url, as: "desk")
    let laptop = launchApp(sharing: dropbox.url, as: "laptop")

    desk.showTodaysTip()
    #expect(desk.tip?.text.contains("Settings → Tips") == true)

    desk.dismissTip()
    laptop.reload()

    #expect(desk.tip == nil)
    #expect(laptop.tip == nil)
  }

  @Test(
    "tips written in Settings come one a day, none twice until all have come, and never the same two days running",
    .scenario("tips", "One a day"))
  func tipsComeOneADayAndCycle() throws {
    let dropbox = try TemporaryDirectory()
    defer { dropbox.remove() }
    let desk = launchApp(sharing: dropbox.url, as: "desk")
    desk.removeTip(.welcome)
    desk.addTip("Breathe")
    desk.addTip("Drink water")
    var seen: [String] = []

    for day in ["2026-10-19", "2026-10-20", "2026-10-21", "2026-10-22"] {
      launchApp(sharing: dropbox.url, as: "desk", today: date(day)).showTodaysTip()
      let laptop = launchApp(sharing: dropbox.url, as: "laptop", today: date(day))
      seen.append(laptop.tip?.text ?? "none")
    }

    #expect(Set(seen.prefix(2)) == ["Breathe", "Drink water"])
    #expect(seen[2] != seen[1])
    #expect(seen[3] != seen[2])
  }

  @Test("turning tips off hides the tip until they are turned back on", .scenario("tips", "Turning tips off"))
  func turningTipsOff() throws {
    let dropbox = try TemporaryDirectory()
    defer { dropbox.remove() }
    let desk = launchApp(sharing: dropbox.url, as: "desk")

    desk.setTipsEnabled(false)
    #expect(desk.tip == nil)

    desk.setTipsEnabled(true)
    desk.showTodaysTip()
    #expect(desk.tip != nil)
  }
}
