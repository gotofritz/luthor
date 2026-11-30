import Foundation

/// A time of day, as minutes after midnight, as a date on today for the date pickers. Built from the hour and
/// minute on the wall clock, never by adding minutes to midnight: a day that changes to or from summer time is
/// an hour longer or shorter, and that would shift the time by an hour.
func clockDate(minutes: Int) -> Date {
  let calendar = Calendar.current
  let midnight = calendar.startOfDay(for: Date())
  let day = calendar.date(byAdding: .day, value: minutes / (24 * 60), to: midnight) ?? midnight
  let rest = minutes % (24 * 60)
  return calendar.date(bySettingHour: rest / 60, minute: rest % 60, second: 0, of: day) ?? day
}

/// An end picked in a date picker, in minutes after the midnight of the day: one before the start is after
/// midnight, on the day that follows.
func endMinutes(_ date: Date, after start: Int) -> Int {
  let minutes = minutesOfDay(date)
  return minutes < start ? minutes + 24 * 60 : minutes
}

/// The minutes after midnight of a date picked in a date picker.
func minutesOfDay(_ date: Date) -> Int {
  let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
  return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
}
