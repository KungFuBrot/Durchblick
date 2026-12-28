import 'dart:io';
import 'dart:ui';

import 'package:durchblick/benefits_page.dart';
import 'package:durchblick/charts.dart';
import 'package:durchblick/profile.dart';
import 'package:durchblick/texts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const de = Texts(Lang.de), en = Texts(Lang.en);

  test('numbers', () {
    expect([de.number(0), de.number(999), de.number(1234567), de.number(1234.56, 1)], ['0', '999', '1.234.567', '1.234,6']);
    expect([en.number(1234567), en.number(1234.56, 1)], ['1,234,567', '1,234.6']);
    expect([de.number(-1234.5, 1), de.number(-0.04, 1)], ['−1.234,5', '0,0']);
    expect([de.signed(0.1), de.signed(-1.9), de.signed(0)], ['+0,1', '−1,9', '±0,0']);
    expect([de.percent(62.7), en.percent(62.7)], ['62,7\u00a0%', '62.7%']);
    expect([de.euro(1249.5), en.euro(1249.5)], ['1.250\u00a0€', '€1,250']);
    expect([de.dollarBillions(38384), en.dollarBillions(38384), en.dollarBillions(11.4)], ['38,4\u00a0Bio.\u00a0\$', '\$38.4\u00a0tn', '\$11\u00a0bn']);
  });

  test('dates', () {
    expect([de.longDate('2026-12-08T04:00:00Z'), en.longDate('2026-12-08')], ['8. Dezember 2026', '8 December 2026']);
    expect([de.shortDate('2027-01-05'), en.shortDate('2027-01-05')], ['05.01.', '5 Jan']);
    expect([de.monthName('2026-03'), en.monthName('2026-03')], ['März 2026', 'March 2026']);
    expect([de.quarterName('2026-Q3'), en.quarterName('2026-Q3')], ['3. Quartal 2026', 'Q3 2026']);
  });

  test('language: own choice, otherwise like the phone, English for all others', () {
    final p = Profile();
    expect([for (final l in ['de', 'en', 'tr']) p.textsFor(Locale(l)).lang], [Lang.de, Lang.en, Lang.en]);
    p.lang = Lang.de;
    expect(p.textsFor(const Locale('en')).lang, Lang.de);
  });

  test('amounts as people type them, German or English', () {
    expect({for (final s in ['1250', '1.250,50', '1,250.50', '1.250', '1,250', '1250.5', '12,5', ' 800 € ']) s: parseAmount(s)}, {
      '1250': 1250, '1.250,50': 1250.5, '1,250.50': 1250.5, '1.250': 1250, '1,250': 1250, '1250.5': 1250.5, '12,5': 12.5, ' 800 € ': 800, //
    });
    for (final wrong in ['', ',', '.', '1,2,3', '-5', 'abc', '99999999999']) {
      expect(parseAmount(wrong), null, reason: wrong);
    }
  });

  test('axes: enough decimals for every step, round years', () {
    expect([20.0, 2.5, 0.5, 0.25, 0.1, 2.5e6 / 1e6].map(decimalsOf), [0, 1, 1, 2, 1, 1]);
    List<String> shown(int first, int last, double room) {
      final years = [for (var y = first; y <= last; y++) '$y'];
      final named = labelledYears(years, room);
      return [for (final (i, y) in years.indexed) if (named[i]) y];
    }

    expect(shown(1960, 2070, 6), ['1960', '1980', '2000', '2020', '2040', '2060']);
    expect(shown(2015, 2025, 4), ['2015', '2020', '2025']);
    expect(shown(2015, 2025, 6), ['2015', '2017', '2019', '2021', '2023', '2025']);
    expect(labelledYears(['1', '2', '3', '4'], 2), [true, false, true, false]);
  });

  test('events stand at the right place in years, quarters and months', () {
    final years = [for (var y = 1970; y <= 2025; y++) '$y'];
    List<(String, String?)?> at(List<String> periods) => [
      for (final e in ChartEvent.values)
        if (e.placeIn(periods) case (final from, final until)) (periods[from], until == null ? null : periods[until]) else null,
    ];
    expect(at(years), [('2003', null), ('2008', null), ('2020', '2022'), ('2022', null)]);
    expect(at([for (final y in years) for (var q = 1; q <= 4; q++) '$y-Q$q']), [('2003-Q1', null), ('2008-Q3', null), ('2020-Q1', '2022-Q4'), ('2022-Q4', null)]);
    expect(at([for (final y in years) for (var m = 1; m <= 12; m++) '$y-${'$m'.padLeft(2, '0')}']), [('2003-03', null), ('2008-09', null), ('2020-03', '2022-12'), ('2022-11', null)]);
    expect(at(['2023-11', '2023-12']), [null, null, null, null]);
    expect(at(['1', '2']), [null, null, null, null]);
  });

  test('names of events never touch', () {
    final marks = EventMark.place([EventMark('Agenda 2010', 33, null, 160, 38), EventMark('Finanzkrise', 38, null, 182, 36), EventMark('Corona', 50, 52, 240, 24)]);
    expect([for (final m in marks) m.row], [0, 1, 0]);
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

  test('smooth lines invent no highs or lows', () {
    const points = [Offset(0, 10), Offset(10, 10), Offset(20, 90), Offset(30, 20), Offset(40, 20), Offset(50, 60)];
    final path = smoothPath(points);
    final box = path.getBounds();
    expect((box.top, box.bottom), (10, 90));
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 0.5) {
        final p = metric.getTangentForOffset(d)!.position;
        final i = (p.dx / 10).floor().clamp(0, 4);
        final (a, b) = (points[i].dy, points[i + 1].dy);
        expect(p.dy, inInclusiveRange((a < b ? a : b) - 0.05, (a > b ? a : b) + 0.05));
      }
    }
  });

  test('no text is missing in one language', () {
    for (final file in Directory('lib').listSync().whereType<File>()) {
      final code = file.readAsStringSync();
      expect(code, isNot(contains("t('',")), reason: file.path);
      // Umlauts outside of t(..., ...) pairs, names from the data and comments would be untranslated.
      for (final line in code.split('\n')) {
        final text = line.replaceAll(RegExp(r'//.*'), '');
        if (RegExp("'[^']*[äöüß][^']*'").hasMatch(text) && !text.contains('t(') && !text.contains('Texts.of(context)(') && !line.contains("'Złoty'")) {
          final path = file.path.replaceAll(r'\', '/');
          expect(['lib/texts.dart', 'lib/profile.dart', 'lib/rules.dart'].contains(path) || RegExp(r"^\s+'").hasMatch(line), true, reason: '$path: $line');
        }
      }
    }
  });
}
