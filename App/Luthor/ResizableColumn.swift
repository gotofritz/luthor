import AppKit
import LuthorViewModels
import SwiftUI

/// A column of the browser that can be resized, as in Finder: a grip at the foot of its right edge is dragged to make
/// the column wider or narrower. A column with titles is as wide as its widest title until it is dragged, and a
/// double click toggles it between that and its usual width; a column with nothing to fit has its usual width, and
/// a double click gives it back after a drag. Each column keeps the width it was dragged to; see
/// `LibraryViewModel.setColumnWidth`.
struct ResizableColumn: ViewModifier {
  let library: LibraryViewModel
  /// What the width is kept under.
  let id: String
  /// The width until the column is resized.
  let usually: Double
  /// The width that shows the content whole, if the column has titles to fit; it is the width until a drag.
  let fit: (() -> Double?)?
  @State private var widthWhenDragBegan: Double?

  func body(content: Content) -> some View {
    let width = library.columnWidth(of: id, usually: usually, fitted: fit?())
    return
      content
      .frame(width: width)
      .preference(key: ColumnWidthsKey.self, value: [width])
      .overlay(alignment: .bottomTrailing) {
        ColumnResizeHandle(
          onBegin: { widthWhenDragBegan = library.columnWidth(of: id, usually: usually, fitted: fit?()) },
          onDrag: { moved in
            library.setColumnWidth((widthWhenDragBegan ?? usually) + moved, of: id)
          },
          onDoubleClick: { library.toggleColumnFit(of: id, usually: usually, fitted: fit?()) }
        )
        .frame(width: 12, height: 20)
        .padding(.bottom, 4)
        .help("Drag to resize, double-click to switch between fitted and usual width")
      }
  }
}

/// The widths of the columns shown, left to right, so the top bar can line its search box up with the first.
struct ColumnWidthsKey: PreferenceKey {
  static let defaultValue: [Double] = []

  static func reduce(value: inout [Double], nextValue: () -> [Double]) {
    value += nextValue()
  }
}

extension View {
  /// Makes the column resizable; `fit` gives the width that shows its content whole.
  func resizableColumn(
    _ library: LibraryViewModel, id: String, usually: Double, fit: (() -> Double?)? = nil
  ) -> some View {
    modifier(ResizableColumn(library: library, id: id, usually: usually, fit: fit))
  }
}

/// How wide a title is when a row shows it.
func titleWidth(_ title: String) -> Double {
  let font = NSFont.systemFont(ofSize: NSFont.systemFontSize)
  return Double(title.size(withAttributes: [.font: font]).width.rounded(.up))
}
