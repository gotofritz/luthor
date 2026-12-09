import Foundation
import LuthorDomain
import LuthorStore
import Testing

@Suite("When the system wall clock is read")
struct SystemWallClockTests {
  @Test("it gives the current time in whole seconds")
  func givesTheCurrentTime() {
    let before = Int64(Date().timeIntervalSince1970.rounded(.down))

    let now = SystemWallClock().now().secondsSince1970

    let after = Int64(Date().timeIntervalSince1970.rounded(.up))
    #expect((before...after).contains(now))
  }

  @Test("the app's commands stamp the events they write")
  func appCommandsStampEvents() throws {
    let events = try Commands.onThisMac(deviceID: DeviceID("mac")).capture(title: "Buy milk", in: .default, log: [])

    #expect(events.allSatisfy { $0.writtenAt != nil })
  }
}
