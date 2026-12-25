import 'package:durchblick/benefits_page.dart';
import 'package:durchblick/charts.dart';
import 'package:durchblick/format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('numbers', () {
    expect(number(0), '0');
    expect(number(999), '999');
    expect(number(1234567), '1.234.567');
    expect(number(1234.56, 1), '1.234,6');
    expect(number(-1234.5, 1), '−1.234,5');
    expect(number(-0.04, 1), '0,0');
    expect(signed(0.1), '+0,1');
    expect(signed(-1.9), '−1,9');
    expect(signed(0), '±0,0');
  });

  test('dates', () {
    expect(longDate('2026-12-18T04:00:00Z'), '18. Dezember 2026');
    expect(shortDate('2027-01-05'), '05.01.');
    expect(monthName('2026-03'), 'März 2026');
    expect(quarterName('2026-Q3'), '3. Quartal 2026');
  });

  test('amounts as people type them', () {
    expect(parseAmount('1250'), 1250);
    expect(parseAmount('1.250,50'), 1250.5);
    expect(parseAmount('1.250'), 1250);
    expect(parseAmount('1250.5'), 1250.5);
    expect(parseAmount('12,5'), 12.5);
    expect(parseAmount(' 800 € '), 800);
    for (final wrong in ['', ',', '.', '1,2,3', '-5', 'abc', '99999999999']) {
      expect(parseAmount(wrong), null, reason: wrong);
    }
  });

  test('axis steps are round and enclose the values', () {
    expect(axisTicks(0, 205), [0, 100, 200, 300]);
    expect(axisTicks(-8.9, 8.6), [-10, -5, 0, 5, 10]);
    for (final (low, high) in [(100.0, 145.7), (0.0, 0.03), (0.0, 1364706.0), (5.0, 5.0)]) {
      final ticks = axisTicks(low, high);
      expect(ticks.first, lessThanOrEqualTo(low));
      expect(ticks.last, greaterThanOrEqualTo(high));
      expect(ticks.length, inInclusiveRange(2, 8));
    }
  });
}
