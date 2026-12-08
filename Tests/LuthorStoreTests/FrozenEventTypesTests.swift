import Foundation
import LuthorStore
import Testing

@Suite("Given the list of event types frozen with the event format")
struct FrozenEventTypesTests {
  private func frozen() throws -> [String] {
    guard let url = Bundle.module.url(forResource: "frozen-event-types", withExtension: "txt", subdirectory: "Fixtures")
    else { throw CocoaError(.fileNoSuchFile) }
    return try String(contentsOf: url, encoding: .utf8).split(separator: "\n").map(String.init)
  }

  @Test("no frozen type has been renamed or removed")
  func noFrozenTypeIsGone() throws {
    let missing = Set(try frozen()).subtracting(EventLine.knownTypes)

    #expect(missing.isEmpty, "event types renamed or removed, which breaks old logs: \(missing.sorted())")
  }

  @Test("a type added to the code is added to the list, on purpose")
  func everyTypeIsListed() throws {
    let unlisted = Set(EventLine.knownTypes).subtracting(try frozen())

    #expect(unlisted.isEmpty, "add these new event types to Fixtures/frozen-event-types.txt: \(unlisted.sorted())")
  }

  @Test("the list names each type once")
  func eachTypeOnce() throws {
    let names = try frozen()

    #expect(Set(names).count == names.count)
  }
}
