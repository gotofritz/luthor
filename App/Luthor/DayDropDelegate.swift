import LuthorDomain
import LuthorViewModels
import SwiftUI

/// Follows a drag over the hour grid: a dragged task shows where it would land while the others make room, and
/// the drop keeps that.
struct DayDropDelegate: DropDelegate {
  let library: LibraryViewModel
  let firstHour: Int
  let hourHeight: CGFloat
  /// The room the grid has above its first hour, which the pointer's position counts in.
  let topInset: CGFloat

  /// The minute the dragged block would start at: the pointer's, less where the block was held.
  private func minute(at location: CGPoint) -> Int {
    library.landingMinute(
      forPointer: gridMinute(
        fromTop: Double(location.y - topInset), firstHour: firstHour, hourHeight: Double(hourHeight)))
  }

  func dropUpdated(info: DropInfo) -> DropProposal? {
    if let dragged = library.draggedTaskID {
      library.dragPreview = (dragged, min(minute(at: info.location), library.dayLimit - 15))
    } else if let dragged = library.draggedBlockID {
      library.previewBlock(dragged, toStart: minute(at: info.location))
    }
    return DropProposal(operation: .move)
  }

  func dropExited(info: DropInfo) {
    library.dragPreview = nil
    library.blockPreview = nil
  }

  func performDrop(info: DropInfo) -> Bool {
    let minute = minute(at: info.location)
    library.dragPreview = nil
    library.blockPreview = nil
    library.endDrag()
    guard let provider = info.itemProviders(for: [.text]).first else { return false }
    _ = provider.loadObject(ofClass: NSString.self) { item, _ in
      guard let dropped = item as? String else { return }
      Task { @MainActor in
        if let blockID = DayBlockView.blockID(in: dropped) {
          library.moveBlock(blockID, toStart: minute)
        } else {
          library.place(TaskID(dropped), atMinute: min(minute, library.dayLimit - 15))
        }
      }
    }
    return true
  }
}
