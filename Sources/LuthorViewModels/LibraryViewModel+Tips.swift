import LuthorDomain

// Tips: the one the header shows each day, and the list edited in Settings. None of it can be taken back with
// Undo, and none of it is a change the user asked for in the library, so none of it is kept for it.
extension LibraryViewModel {
  /// Records that today's tip is shown, so tomorrow brings the next one. The app calls it when the header
  /// appears and when the day changes; it writes nothing if today's tip was recorded or tips are off.
  public func showTodaysTip() {
    let day = clock()
    perform(recordsUndo: false) { (log) throws(CommandError) in try commands.showTip(on: day, log: log) }
  }

  /// Hides the tip for the rest of the day, on every Mac that shares the log.
  public func dismissTip() {
    let day = clock()
    perform(recordsUndo: false) { (log) throws(CommandError) in try commands.dismissTip(on: day, log: log) }
  }

  /// Turns the tip in the header on or off.
  public func setTipsEnabled(_ enabled: Bool) {
    perform(recordsUndo: false) { (log) throws(CommandError) in
      try commands.changeSetting(.tipsEnabled, to: enabled ? nil : "0", log: log)
    }
  }

  /// Adds a tip at the end of the list; a blank one is not added.
  public func addTip(_ text: String) {
    perform(recordsUndo: false) { (log) throws(CommandError) in try commands.addTip(text, log: log) }
  }

  /// Changes the text of a tip; a blank text leaves it as it was.
  public func editTip(_ tipID: TipID, text: String) {
    perform(recordsUndo: false) { (log) throws(CommandError) in try commands.editTip(tipID, text: text, log: log) }
  }

  public func removeTip(_ tipID: TipID) {
    perform(recordsUndo: false) { (log) throws(CommandError) in try commands.removeTip(tipID, log: log) }
  }

  /// Imports one tip for each non-blank line of `text`: after the tips there, or in place of them.
  public func importTips(_ text: String, replacing: Bool) {
    perform(recordsUndo: false) { (log) throws(CommandError) in
      try commands.importTips(text, replacing: replacing, log: log)
    }
  }
}
