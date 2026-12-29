/// Calendar helpers for streaks and daily rows.
///
/// Local calendar dates are compared through UTC midnight of their year, month
/// and day. That keeps a 23 or 25 hour daylight saving day, and a time zone
/// change, from turning into zero or two days.
DateTime dateOnly(DateTime at) => DateTime(at.year, at.month, at.day);

int calendarDaysBetween(DateTime from, DateTime to) {
  final DateTime a = DateTime.utc(from.year, from.month, from.day);
  final DateTime b = DateTime.utc(to.year, to.month, to.day);
  return b.difference(a).inDays;
}

bool sameLocalDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
