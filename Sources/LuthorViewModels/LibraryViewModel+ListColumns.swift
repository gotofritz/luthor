/// The columns each view shows, chosen from a context menu on a header. Each view keeps its own choice, and
/// the app keeps them per device through `onListColumnsChanged`; like a sort, it is only a way of showing the list
/// and writes nothing to the log.
extension LibraryViewModel {
  /// The view a list belongs to, which is what keeps the columns: every column of Projects is one view.
  func view(ofList listID: String) -> String {
    listID == "top" || listID.hasPrefix("project-") ? "projects" : listID
  }

  /// What a view shows until a header is used: everything, and the date only in Prios and Today.
  private func defaultColumns(ofView view: String) -> Set<ListColumn> {
    let showsWhen = view == Self.prioritiesListID || view == Self.candidatesListID
    return showsWhen ? Set(ListColumn.allCases) : Set(ListColumn.allCases).subtracting([.when])
  }

  /// Whether the view the list is in shows the column.
  public func isColumnShown(_ column: ListColumn, inList listID: String) -> Bool {
    let viewKey = view(ofList: listID)
    return (listColumns[viewKey] ?? defaultColumns(ofView: viewKey)).contains(column)
  }

  /// Turns the column on or off for the view the list is in.
  public func toggleColumn(_ column: ListColumn, inList listID: String) {
    let viewKey = view(ofList: listID)
    var shown = listColumns[viewKey] ?? defaultColumns(ofView: viewKey)
    if shown.contains(column) { shown.remove(column) } else { shown.insert(column) }
    listColumns[viewKey] = shown
    onListColumnsChanged?(listColumns)
    present()
  }
}
