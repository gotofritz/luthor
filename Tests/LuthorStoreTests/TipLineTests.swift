import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

@Suite("When a tip event is written to the log")
struct TipLineTests {
  @Test("TipSet is one line with the tip and its text", .scenario("tips", "TipSet"))
  func tipSetLine() throws {
    let line = try EventLine.encode(tipSet("k1", "Breathe", id: "e1", lamport: 1))

    #expect(line == #"{"data":{"text":"Breathe","tipID":"k1"},"device":"mac","id":"e1","lamport":1,"type":"TipSet"}"#)
    #expect(try EventLine.decode(line) == tipSet("k1", "Breathe", id: "e1", lamport: 1))
  }

  @Test("TipShown is one line with the day", .scenario("tips", "TipShown"))
  func tipShownLine() throws {
    let line = try EventLine.encode(tipShown("k1", on: "2026-10-19", id: "e1", lamport: 1))

    #expect(
      line == #"{"data":{"day":"2026-10-19","tipID":"k1"},"device":"mac","id":"e1","lamport":1,"type":"TipShown"}"#)
    #expect(try EventLine.decode(line) == tipShown("k1", on: "2026-10-19", id: "e1", lamport: 1))
  }

  @Test("TipRemoved is one line with the tip", .scenario("tips", "TipRemoved"))
  func tipRemovedLine() throws {
    let line = try EventLine.encode(tipRemoved("k1", id: "e1", lamport: 1))

    #expect(line == #"{"data":{"tipID":"k1"},"device":"mac","id":"e1","lamport":1,"type":"TipRemoved"}"#)
    #expect(try EventLine.decode(line) == tipRemoved("k1", id: "e1", lamport: 1))
  }

  @Test("TipsRewound is one line with the tip kept", .scenario("tips", "TipsRewound"))
  func tipsRewoundLine() throws {
    let line = try EventLine.encode(tipsRewound(keeping: "k1", id: "e1", lamport: 1))

    #expect(line == #"{"data":{"keeping":"k1"},"device":"mac","id":"e1","lamport":1,"type":"TipsRewound"}"#)
    #expect(try EventLine.decode(line) == tipsRewound(keeping: "k1", id: "e1", lamport: 1))
  }
}
