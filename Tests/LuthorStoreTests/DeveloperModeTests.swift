import Foundation
import LuthorStore
import Testing

@Suite("Given Developer mode")
struct DeveloperModeTests {
  private static let start = Date(timeIntervalSince1970: 1_796_731_200)

  @Test("it starts off", .scenario("diagnostics", "It starts off"))
  func itStartsOff() {
    #expect(!DeveloperMode().isOn(at: Self.start))
  }

  @Test(
    "turned on, it stays on for 24 hours and then switches itself off",
    .scenario("diagnostics", "It switches itself off"))
  func itSwitchesItselfOff() {
    let mode = DeveloperMode().turnedOn(at: Self.start)

    #expect(mode.isOn(at: Self.start))
    #expect(mode.isOn(at: Self.start.addingTimeInterval(24 * 3600 - 1)))
    #expect(!mode.isOn(at: Self.start.addingTimeInterval(24 * 3600)))
  }

  @Test("turned off, it is off", .scenario("diagnostics", "Turned off"))
  func itCanBeTurnedOff() {
    let mode = DeveloperMode().turnedOn(at: Self.start).turnedOff()

    #expect(!mode.isOn(at: Self.start))
  }

  @Test("turning it on again starts the 24 hours again", .scenario("diagnostics", "Turned on again"))
  func turningItOnAgainRestartsTheClock() {
    let later = Self.start.addingTimeInterval(20 * 3600)
    let mode = DeveloperMode().turnedOn(at: Self.start).turnedOn(at: later)

    #expect(mode.isOn(at: later.addingTimeInterval(23 * 3600)))
  }

  @Test("it is kept as plain data, for the app to put in its defaults", .scenario("diagnostics", "Kept as data"))
  func itRoundTrips() throws {
    let mode = DeveloperMode().turnedOn(at: Self.start)

    let data = try JSONEncoder().encode(mode)

    #expect(try JSONDecoder().decode(DeveloperMode.self, from: data) == mode)
  }
}
