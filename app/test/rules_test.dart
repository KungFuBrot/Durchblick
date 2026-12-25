// The app must judge exactly like the website: 600 households, compared word for word.
import 'dart:convert';
import 'dart:io';

import 'package:durchblick/rules.dart';
import 'package:durchblick/texts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final params = jsonDecode(File('../public/data/leistungen.json').readAsStringSync()) as Map<String, dynamic>;
  final rules = BenefitRules(params['params'] as Map<String, dynamic>);

  test('same results as rules.js', () {
    final file = jsonDecode(File('test/rules_vectors.json').readAsStringSync()) as Map<String, dynamic>;
    final texts = (file['texts'] as List).cast<String>();
    final cases = (file['cases'] as List).cast<Map<String, dynamic>>();
    expect(cases.length, greaterThanOrEqualTo(600));
    for (final c in cases) {
      final results = rules.check(BenefitInput.fromJson(c['input'] as Map<String, dynamic>));
      final expected = [for (final r in (c['results'] as List).cast<List<dynamic>>()) [r[0], r[1], r[2], texts[r[3] as int]]];
      expect([for (final r in results) [r.id, r.status.name, r.amount, r.reasons.join('|')]], expected, reason: jsonEncode(c['input']));
    }
  });

  test('English: same judgement, same numbers, no German left', () {
    final file = jsonDecode(File('test/rules_vectors.json').readAsStringSync()) as Map<String, dynamic>;
    List<String> digits(String s) => [for (final m in RegExp(r'\d[\d.,]*\d|\d').allMatches(s)) m[0]!.replaceAll(RegExp('[.,]'), '')];
    final seen = <String>{};
    for (final c in (file['cases'] as List).cast<Map<String, dynamic>>()) {
      final input = BenefitInput.fromJson(c['input'] as Map<String, dynamic>);
      final de = rules.check(input), en = rules.check(input, const Texts(Lang.en));
      for (final (i, d) in de.indexed) {
        final e = en[i];
        expect((e.id, e.status, e.law, e.link, e.reasons.length), (d.id, d.status, d.law, d.link, d.reasons.length));
        expect(digits(e.amount), digits(d.amount));
        for (final (k, reason) in d.reasons.indexed) {
          if (!reason.contains('ElterngeldPlus') && !reason.contains('1 gibt es')) expect(digits(e.reasons[k]), digits(reason), reason: reason);
          expect(e.reasons[k], isNot(reason));
          seen.add(e.reasons[k]);
        }
        expect(e.amount, isNot(matches(RegExp('Monat|grob|bis'))));
      }
    }
    for (final text in seen) {
      expect(text, isNot(matches(RegExp(r'\b(der|die|das|und|nicht|ist|dein|Monat|Euro)\b'))), reason: text);
    }
  });

  test('same names, laws and links as rules.js', () {
    final js = File('../public/js/rules.js').readAsStringSync();
    for (final r in rules.check(const BenefitInput(age: 40))) {
      expect(js, contains('"${r.name}"'));
      expect(js, contains('"${r.law}"'));
      if (r.id != 'bafoeg') expect(js, contains('"${r.link}"')); // written with umlaut there
    }
  });
}
