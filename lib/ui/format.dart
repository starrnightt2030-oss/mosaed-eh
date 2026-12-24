import 'package:phone_numbers_parser/phone_numbers_parser.dart';

const _months = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

String shortDate(DateTime d) {
  final now = DateTime.now();
  if (d.year == now.year && d.month == now.month && d.day == now.day) {
    return 'النهارده';
  }
  return '${d.day} ${_months[d.month - 1]}${d.year == now.year ? '' : ' ${d.year}'}';
}

String prettyPhone(String e164) {
  try {
    final p = PhoneNumber.parse(e164);
    return p.international == e164 ? p.format() : e164;
  } catch (_) {
    return e164;
  }
}

/// The number for use inside Arabic text, kept left to right.
String isolatedPhone(String e164) => '\u2066${prettyPhone(e164)}\u2069';

/// Arabic plural: one, two, 3 to 10, and the rest.
String count(int n, String one, String two, String few, String many) =>
    switch (n) {
      0 => 'مفيش $few',
      1 => one,
      2 => two,
      _ when n % 100 >= 3 && n % 100 <= 10 => '$n $few',
      _ => '$n $many',
    };

String numbers(int n) => count(n, 'رقم واحد', 'رقمين', 'أرقام', 'رقم');
