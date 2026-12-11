import Foundation
import LuthorDomain
import LuthorTestSupport
import LuthorViewModels
import Testing

private let oldLog = [
  captured("t1", "water the plants", lamport: 1), repeatSet("t1", RepeatRule(every: 1, unit: .week), lamport: 2),
  completed("t1", on: "2026-10-05", lamport: 3), recurred("t1", as: "t2", due: "2026-10-12", lamport: 4),
]

private struct BackupFailed: Error {}

@MainActor
@Suite("When the old data is migrated from Settings")
struct MigrationViewModelTests {
  @Test("a backup is made first, then the events are written and the user is told")
  func backsUpThenMigrates() {
    let (library, log) = makeInbox(oldLog)
    var order: [String] = []
    library.onBackUpBeforeMigration = {
      order.append("backup \(log.events.count)")
      return "/backups/migrate-1"
    }

    library.migrateOldData()

    #expect(order == ["backup 4"])
    #expect(log.events.count > 4)
    #expect(library.migrationMessage?.contains("/backups/migrate-1") == true)
    #expect(library.tasks.map(\.id) == [TaskID("t2")])
    #expect(library.entries(of: TaskID("t2")).map(\.text) == ["Done"])
  }

  @Test("nothing is written when the backup fails")
  func failedBackupWritesNothing() {
    let (library, log) = makeInbox(oldLog)
    library.onBackUpBeforeMigration = { throw BackupFailed() }

    library.migrateOldData()

    #expect(log.events.count == 4)
    #expect(library.migrationMessage?.contains("nothing was changed") == true)
  }

  @Test("a second run says there is nothing to migrate and makes no backup")
  func secondRunHasNothingToDo() {
    let (library, log) = makeInbox(oldLog)
    var backups = 0
    library.onBackUpBeforeMigration = {
      backups += 1
      return "/backups/x"
    }
    library.migrateOldData()
    let written = log.events.count

    library.migrateOldData()

    #expect(backups == 1)
    #expect(log.events.count == written)
    #expect(library.migrationMessage == "Nothing to migrate.")
  }
}
