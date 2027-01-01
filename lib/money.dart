/// How the app writes rupees, months and days.
library;

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', //
  'August', 'September', 'October', 'November', 'December',
];
const _days = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday', //
];

/// ₹1,27,050: the last three digits, then groups of two.
String rupees(int n) {
  final s = n.abs().toString();
  if (s.length <= 3) return '${n < 0 ? '−' : ''}₹$s';
  final tail = s.substring(s.length - 3);
  var head = s.substring(0, s.length - 3);
  final parts = <String>[];
  while (head.length > 2) {
    parts.insert(0, head.substring(head.length - 2));
    head = head.substring(0, head.length - 2);
  }
  parts.insert(0, head);
  return '${n < 0 ? '−' : ''}₹${parts.join(',')},$tail';
}

const covered = '₹ ••••';

String two(int n) => n.toString().padLeft(2, '0');

/// 2026-12-31, the way every date is stored.
String dayKey(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${two(d.month)}-${two(d.day)}';

/// 2026-12, the way every month is stored.
String monthKey(DateTime d) => dayKey(d).substring(0, 7);

/// Reads 2026-12-31 and refuses anything else, including 2026-02-31.
DateTime? readDay(String s) {
  if (!RegExp(r'^\d{4}-\d\d-\d\d$').hasMatch(s)) return null;
  final d = DateTime(
    int.parse(s.substring(0, 4)),
    int.parse(s.substring(5, 7)),
    int.parse(s.substring(8)),
  );
  return dayKey(d) == s ? d : null;
}

bool isMonth(String s) => RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(s);

String addMonths(String key, int n) {
  final y = int.parse(key.substring(0, 4)), m = int.parse(key.substring(5));
  return monthKey(DateTime(y, m + n));
}

String nextMonth(String key) => addMonths(key, 1);
String monthBefore(String key) => addMonths(key, -1);

/// 1 from December to January, below zero when [to] is earlier.
int monthsBetween(String from, String to) {
  int count(String key) => int.parse(key.substring(0, 4)) * 12 + int.parse(key.substring(5));
  return count(to) - count(from);
}

/// "December", or "December 2025" when it is not this year.
String monthName(String key, DateTime now) {
  final name = _months[int.parse(key.substring(5)) - 1];
  final year = key.substring(0, 4);
  return year == '${now.year}' ? name : '$name $year';
}

String monthAndYear(String key) =>
    '${_months[int.parse(key.substring(5)) - 1]} ${key.substring(0, 4)}';

int daysIn(String month) {
  final y = int.parse(month.substring(0, 4)), m = int.parse(month.substring(5));
  return DateTime(y, m + 1, 0).day;
}

/// "12 December", with the year only when it is not this year.
String shortDay(DateTime d, DateTime now) =>
    '${d.day} ${_months[d.month - 1]}${d.year == now.year ? '' : ' ${d.year}'}';

/// "Saturday 12 December", with the year only when it is not this year.
String longDay(DateTime d, DateTime now) => '${_days[d.weekday - 1]} ${shortDay(d, now)}';

/// "Today, 18 December" and "Yesterday, 17 December" where they fit.
String nearDay(DateTime d, DateTime now) {
  final k = dayKey(d);
  final short = '${d.day} ${_months[d.month - 1]}';
  if (k == dayKey(now)) return 'Today, $short';
  if (k == dayKey(DateTime(now.year, now.month, now.day - 1))) return 'Yesterday, $short';
  return longDay(d, now);
}

/// "31 December, 2:05 pm"
String clock(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '${d.day} ${_months[d.month - 1]}, $h:${two(d.minute)} ${d.hour < 12 ? 'am' : 'pm'}';
}
