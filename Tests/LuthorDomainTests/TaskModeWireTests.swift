import Foundation
import LuthorDomain
import Testing

@Suite("When a task mode is read from the log")
struct TaskModeWireTests {
  private func decode(_ mode: String) throws -> TaskMode {
    let json = Data(#"{"taskID":"t1","mode":"\#(mode)"}"#.utf8)
    return try JSONDecoder().decode(TaskModeSet.self, from: json).mode
  }

  @Test("steps, series and multiple all read as the multiple mode", arguments: ["steps", "series", "multiple"])
  func oldWordsReadAsMultiple(word: String) throws {
    #expect(try decode(word).rawValue == "multiple")
  }

  @Test("standalone stays standalone")
  func standaloneStays() throws {
    #expect(try decode("standalone") == .standalone)
  }

  @Test("a mode this build does not know is reported as unknown")
  func unknownWord() {
    #expect(throws: UnknownValueError.self) { try decode("batch") }
  }

  @Test("the multiple mode is written as multiple")
  func writtenAsMultiple() throws {
    let data = try JSONEncoder().encode(TaskModeSet(taskID: TaskID("t1"), mode: try decode("steps")))

    #expect((String(bytes: data, encoding: .utf8) ?? "").contains(#""mode":"multiple""#))
  }
}
