/// Calendar helpers for streaks and daily rows.
///
/// Local calendar dates are compared through UTC midnight of their year, month
/// and day. That keeps a 23 or 25 hour daylight saving day, and a time zone
/// change, from turning into zero or two days.
///
/// Stored days are moments, and a moment can fall on another date after a
/// flight. Midday keeps its date for a shift of up to half a day, so a solve
/// just after midnight does not turn into the day before.
DateTime middayOf(DateTime at) => DateTime(at.year, at.month, at.day, 12);

int calendarDaysBetween(DateTime from, DateTime to) {
  final DateTime a = DateTime.utc(from.year, from.month, from.day);
  final DateTime b = DateTime.utc(to.year, to.month, to.day);
  return b.difference(a).inDays;
}

bool sameLocalDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
