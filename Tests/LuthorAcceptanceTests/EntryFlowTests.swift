import Foundation
import LuthorDomain
import LuthorStore
import LuthorTestSupport
import LuthorViewModels
import Testing

// A task has a mode (standalone, steps or series) and one list of entries: text, and optionally a tick, a day and
// the minutes spent. Entries are events of their own, so two Macs adding one at once both keep theirs.

@MainActor
@Suite("Given a task on two Macs that share a folder")
struct EntriesOnTwoMacsFlowTests {
  @Test("entries added on both Macs at once survive, and both Macs show the same list")
  func entriesFromBothMacsSurvive() throws {
    let dropbox = try TemporaryDirectory()
    defer { dropbox.remove() }
    let desk = launchApp(sharing: dropbox.url, as: "desk")
    let laptop = launchApp(sharing: dropbox.url, as: "laptop")
    desk.capture("write report")
    laptop.reload()
    let report = try desk.task("write report")
    desk.setMode(report, to: .multiple)
    laptop.reload()

    desk.addEntry(to: report, text: "outline")
    laptop.addEntry(to: report, text: "first draft")
    desk.reload()
    laptop.reload()

    let deskSteps = desk.entries(of: report).map(\.text)
    #expect(Set(deskSteps) == ["outline", "first draft"])
    #expect(laptop.entries(of: report).map(\.text) == deskSteps)
    #expect(laptop.mode(of: report) == .multiple)
  }

  @Test("an entry changed on one Mac and another added on the other both show on each")
  func changeAndAddMeet() throws {
    let dropbox = try TemporaryDirectory()
    defer { dropbox.remove() }
    let desk = launchApp(sharing: dropbox.url, as: "desk")
    let laptop = launchApp(sharing: dropbox.url, as: "laptop")
    desk.capture("write report")
    let report = try desk.task("write report")
    desk.addEntry(to: report, text: "outline")
    laptop.reload()
    let outline = try #require(laptop.entries(of: report).first).id

    laptop.updateEntry(outline, of: report, text: "outline v2")
    desk.addEntry(to: report, text: "draft")
    desk.reload()
    laptop.reload()

    #expect(desk.entries(of: report).map(\.text).sorted() == ["draft", "outline v2"])
    #expect(laptop.entries(of: report).map(\.text).sorted() == ["draft", "outline v2"])
  }
}

@MainActor
@Suite("Given a task with a mode and entries")
struct EntriesOfATaskFlowTests {
  @Test("a task is standalone to begin with, and its mode and entries survive a relaunch")
  func modeAndEntriesSurviveARelaunch() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let url = dir.file("events.jsonl")
    let library = launchApp(on: url)
    library.capture("write report")
    let report = try library.task("write report")
    #expect(library.mode(of: report) == .standalone)
    #expect(library.entries(of: report).isEmpty)

    library.setMode(report, to: .multiple)
    library.addEntry(to: report, text: "monthly numbers", date: date("2026-10-19"), minutes: 45)

    let relaunched = launchApp(on: url)
    #expect(relaunched.mode(of: report) == .multiple)
    let entry = try #require(relaunched.entries(of: report).first)
    #expect(entry.text == "monthly numbers")
    #expect(entry.date == date("2026-10-19"))
    #expect(entry.minutes == 45)
    #expect(entry.isDone == false)
  }

  @Test("an entry added to a series starts unticked, and ticking it logs the day and time with no block")
  func seriesEntryStartsUnticked() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("serve summon")
    let task = try library.task("serve summon")
    library.setMode(task, to: .multiple)

    library.addEntry(to: task, text: "talk to the court clerk")
    let entry = try #require(library.entries(of: task).first)
    #expect(entry.isDone == false)
    #expect(entry.date == nil)

    library.setEntry(entry.id, of: task, done: true)
    let ticked = try #require(library.entries(of: task).first)
    #expect(ticked.isDone == true)
    #expect(ticked.date != nil)
    #expect(ticked.minutes == 0)
  }

  @Test("a block of a series takes the next unticked entry, or makes a dash entry when none is left")
  func seriesBlockTakesNextEntry() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("serve summon")
    let task = try library.task("serve summon")
    library.setMode(task, to: .multiple)
    library.addEntry(to: task, text: "talk to the court clerk")

    library.addBlock(forTask: task, start: 600, end: 660)
    #expect(library.entries(of: task).map(\.text) == ["talk to the court clerk"])

    library.addBlock(forTask: task, start: 700, end: 760)
    #expect(library.entries(of: task).map(\.text) == ["talk to the court clerk", "-"])
  }

  @Test(
    "a step added to a task in steps mode starts unticked, and ticking it ticks only that step",
    .scenario("entries-and-steps", "One step"))
  func tickingOneStep() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("write report")
    let report = try library.task("write report")
    library.setMode(report, to: .multiple)
    library.addEntry(to: report, text: "outline")
    library.addEntry(to: report, text: "draft")
    let outline = try #require(library.entries(of: report).first { $0.text == "outline" }).id

    library.setEntry(outline, of: report, done: true)

    #expect(library.entries(of: report).map(\.isDone) == [true, false])
    #expect(library.tasks.contains { $0.id == report })
  }

  @Test("adding, changing and removing an entry can each be undone, and redone", .scenario("entries-and-steps", "Undo"))
  func undoAndRedo() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("write report")
    let report = try library.task("write report")

    library.addEntry(to: report, text: "outline")
    let outline = try #require(library.entries(of: report).first).id
    library.updateEntry(outline, of: report, text: "outline v2")
    library.removeEntry(outline, of: report)
    #expect(library.entries(of: report).isEmpty)

    library.undo()
    #expect(library.entries(of: report).map(\.text) == ["outline v2"])
    library.undo()
    #expect(library.entries(of: report).map(\.text) == ["outline"])
    library.undo()
    #expect(library.entries(of: report).isEmpty)
    library.redo()
    #expect(library.entries(of: report).map(\.text) == ["outline"])
  }

  @Test("changing the mode can be undone, and leaves the entries as they are")
  func undoingAModeChange() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("write report")
    let report = try library.task("write report")
    library.addEntry(to: report, text: "outline")

    library.setMode(report, to: .multiple)
    #expect(library.entries(of: report).map(\.text) == ["outline"])
    library.undo()

    #expect(library.mode(of: report) == .standalone)
    #expect(library.entries(of: report).map(\.text) == ["outline"])
  }

  @Test("a text copy of the library holds the mode and entries, and importing it brings them back")
  func textCopyRoundTrip() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("write report")
    let report = try library.task("write report")
    library.setMode(report, to: .multiple)
    library.addEntry(to: report, text: "outline")
    let outline = try #require(library.entries(of: report).first).id
    library.setEntry(outline, of: report, done: true)
    library.addEntry(to: report, text: "draft")
    let text = try #require(library.exportText())

    let fresh = launchApp(on: dir.file("fresh.jsonl"))
    fresh.importText(text)

    let imported = try fresh.task("write report")
    #expect(fresh.mode(of: imported) == .multiple)
    #expect(fresh.entries(of: imported).map(\.text) == ["outline", "draft"])
    #expect(fresh.entries(of: imported).map(\.isDone) == [true, false])
  }

  @Test("a task that is completed keeps its entries, and takes no new ones")
  func completedTaskKeepsEntries() throws {
    let dir = try TemporaryDirectory()
    defer { dir.remove() }
    let library = launchApp(on: dir.file("events.jsonl"))
    library.capture("write report")
    let report = try library.task("write report")
    library.addEntry(to: report, text: "outline")

    library.complete(report)
    library.addEntry(to: report, text: "late")

    #expect(library.entries(of: report).map(\.text) == ["outline"])
  }
}
