import LuthorDomain
import LuthorViewModels
import SwiftUI

/// An imported calendar event on the day grid: a fixed commitment the tasks flow round. Tinted apart from the
/// accent (tasks) and from the dashed grey of untracked time, with a stripe down its edge; it cannot be dragged or
/// changed here, as its source owns it.
struct DayEventView: View {
  let event: DayEvent
  let hourHeight: CGFloat

  var body: some View {
    let height = blockHeight(minutes: event.end - event.start, hourHeight: hourHeight)
    Group {
      if height < 44 {
        Text("\(event.title)  \(clockText(event.start))")
          .lineLimit(1)
          .truncationMode(.tail)
      } else {
        VStack(alignment: .leading, spacing: 0) {
          Text(event.title)
            .lineLimit(1)
          Text("\(clockText(event.start)) - \(clockText(event.end))")
            .font(.caption)
            .foregroundStyle(.secondary)
        }
      }
    }
    .padding(.horizontal, 8)
    .compactBlock(height)
    .frame(maxWidth: .infinity, alignment: .leading)
    .frame(height: height, alignment: .top)
    .background(Color.indigo.opacity(0.22), in: .rect(cornerRadius: 5))
    .overlay(alignment: .leading) {
      UnevenRoundedRectangle(topLeadingRadius: 5, bottomLeadingRadius: 5)
        .fill(Color.indigo.opacity(0.8))
        .frame(width: 4)
    }
    .contentShape(.rect)
    .help("\(clockText(event.start)) - \(clockText(event.end))  \(event.title) (imported)")
  }
}

/// The events of whole days that cover the day shown, in a strip above the hour grid.
struct AllDayEventsStrip: View {
  let events: [ImportedEvent]

  var body: some View {
    if !events.isEmpty {
      VStack(alignment: .leading, spacing: 2) {
        ForEach(events, id: \.key) { event in
          Label(event.title, systemImage: "calendar")
            .lineLimit(1)
            .font(.callout)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.indigo.opacity(0.22), in: .rect(cornerRadius: 5))
            .help("\(event.title), all day (imported)")
        }
      }
      .padding(.horizontal, 12)
      .padding(.bottom, 8)
    }
  }
}
