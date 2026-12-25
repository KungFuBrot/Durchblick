/// German numbers and dates, without a package for it.
library;

const _months = [
  'Januar', 'Februar', 'März', 'April', 'Mai', 'Juni', //
  'Juli', 'August', 'September', 'Oktober', 'November', 'Dezember',
];

/// 1234.5 -> "1.234,5"
String number(num value, [int digits = 0]) {
  final parts = value.abs().toStringAsFixed(digits).split('.');
  final whole = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => '.');
  final text = parts.length > 1 ? '$whole,${parts[1]}' : whole;
  final isZero = !text.contains(RegExp('[1-9]'));
  return value < 0 && !isZero ? '−$text' : text;
}

String signed(num value, [int digits = 1]) {
  final text = number(value, digits);
  if (!text.contains(RegExp('[1-9]'))) return '±$text';
  return value > 0 ? '+$text' : text;
}

String percent(num value, [int digits = 1]) => '${number(value, digits)}\u00a0%';

/// "2026-12-18" -> "18. Dezember 2026"
String longDate(String iso) {
  final d = _parts(iso);
  return '${d[2]}. ${_months[d[1] - 1]} ${d[0]}';
}

/// "2026-12-18" -> "18.12."
String shortDate(String iso) => '${iso.substring(8, 10)}.${iso.substring(5, 7)}.';

/// "2026-11" -> "November 2026"
String monthName(String period) => '${_months[int.parse(period.substring(5, 7)) - 1]} ${period.substring(0, 4)}';

/// "2026-Q3" -> "3. Quartal 2026"
String quarterName(String period) => '${period.substring(6)}. Quartal ${period.substring(0, 4)}';

List<int> _parts(String iso) => iso.substring(0, 10).split('-').map(int.parse).toList();
