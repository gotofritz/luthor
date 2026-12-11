import LuthorDomain
import LuthorViewModels
import SwiftUI

/// The blocks of the day reviewed that have ended and are not ticked, each with a tick box that is on to begin with:
/// closing the review ticks the ticked ones, with the outcome shown (Finished completes the task, Done for now logs a
/// step or an occurrence and keeps it open). An unticked one is left as it is and carries over. Shown only while there
/// are any.
struct EndedBlocksSection: View {
  @Bindable var library: LibraryViewModel

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Text("Ended blocks: tick to confirm")
        .font(Theme.section)
        .padding([.horizontal, .top], 12)
      ForEach(library.review.endedBlocks, id: \.block.id) { ended in
        EndedBlockRow(library: library, ended: ended)
      }
      Divider()
        .padding(.top, 4)
    }
  }
}

/// One ended block: its tick box, the task (and the step it is for), its times and what ticking it does.
private struct EndedBlockRow: View {
  @Bindable var library: LibraryViewModel
  let ended: ReviewBlock

  var body: some View {
    HStack(spacing: TaskColumns.spacing) {
      Toggle(
        "Confirm",
        isOn: Binding(
          get: { library.isConfirmed(ended.block.id) }, set: { _ in library.toggleReviewBlock(ended.block.id) })
      )
      .labelsHidden()
      .frame(width: TaskColumns.checkbox)
      VStack(alignment: .leading, spacing: 2) {
        Text(ended.task.title)
        if let step = ended.entryText {
          Text(step)
            .font(.caption)
            .foregroundStyle(.secondary)
        }
      }
      Spacer()
      Text("\(clockText(ended.block.start)) - \(clockText(ended.block.end))")
        .font(.caption)
        .monospacedDigit()
        .foregroundStyle(.secondary)
      Text(ended.outcome == .finished ? "Finished" : "Done for now")
        .font(.caption)
        .foregroundStyle(.secondary)
        .frame(width: 80, alignment: .trailing)
    }
    .padding(.horizontal, 12)
    .help("Closing the review ticks this block; untick it to leave it as it is, to carry over")
  }
}
