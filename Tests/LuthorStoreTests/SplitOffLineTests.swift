import LuthorDomain
import LuthorStore
import LuthorTestSupport
import Testing

@Suite("When a split-off event is written to the log")
struct SplitOffLineTests {
  @Test("a TaskSplitOff names the step and the task it was split off from")
  func namesBothTasks() throws {
    let line = try EventLine.encode(splitOff("b", from: "a", id: "e1", lamport: 1))

    #expect(
      line == #"{"data":{"origin":"a","taskID":"b"},"device":"mac","id":"e1","lamport":1,"type":"TaskSplitOff"}"#)
  }

  @Test("it decodes back to the same event")
  func decodesBack() throws {
    let event = splitOff("b", from: "a", id: "e1", lamport: 1)

    #expect(try EventLine.decode(try EventLine.encode(event)) == event)
  }
}
