// The app must judge exactly like the website: 600 households, compared word for word.
import 'dart:convert';
import 'dart:io';

import 'package:durchblick/rules.dart';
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

  test('same names, laws and links as rules.js', () {
    final js = File('../public/js/rules.js').readAsStringSync();
    for (final r in rules.check(const BenefitInput(age: 40))) {
      expect(js, contains('"${r.name}"'));
      expect(js, contains('"${r.law}"'));
      if (r.id != 'bafoeg') expect(js, contains('"${r.link}"')); // written with umlaut there
    }
  });
}
