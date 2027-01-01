import 'dart:convert';
import 'dart:io';

import 'package:durchblick/data.dart';
import 'package:durchblick/parliament.dart';
import 'package:durchblick/profile.dart';
import 'package:durchblick/rules.dart';
import 'package:durchblick/texts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory folder;
  setUp(() => folder = Directory.systemTemp.createTempSync('durchblick'));
  tearDown(() => folder.deleteSync(recursive: true));

  String asset(String name) => File('assets/data/$name.json').readAsStringSync();
  Map<String, dynamic> json(String name) => jsonDecode(asset(name)) as Map<String, dynamic>;
  AppData data(Future<http.Response> Function(http.Request) answer) => AppData(client: MockClient(answer), folder: folder);
  http.Response ok(Object body) => http.Response.bytes(utf8.encode(body is String ? body : jsonEncode(body)), 200);

  test('works without internet from the first start', () async {
    final d = data((_) async => throw const SocketException('offline'));
    await d.loadLocal();
    expect(d.politics.polls.length, greaterThanOrEqualTo(108));
    expect(d.debt.countries.length, 30);
    expect(await d.refresh(), false);
    expect(d.economy.income.periods.first, '2015-Q4');
  });

  test('newer data is shown, saved and used at the next start', () async {
    final newer = json('wirtschaft')..['generated_at'] = '2099-01-01T00:00:00Z';
    final d = data((r) async => r.url.path.endsWith('wirtschaft.json') ? ok(newer) : http.Response('', 404));
    await d.loadLocal();
    var told = 0;
    d.addListener(() => told++);
    expect(await d.refresh(), true);
    expect(told, 1);
    expect(d.economyDate, '2099-01-01T00:00:00Z');
    final next = data((_) async => http.Response('', 500));
    await next.loadLocal();
    expect(next.economyDate, '2099-01-01T00:00:00Z');
  });

  test('older, damaged and newer-format files change nothing', () async {
    for (final bad in <Object>[
      'not json',
      json('politik')..['generated_at'] = '2020-01-01T00:00:00Z',
      json('politik')..['schema_version'] = 2..['generated_at'] = '2099-01-01T00:00:00Z',
      json('politik')..['polls'] = <Object>[]..['generated_at'] = '2099-01-01T00:00:00Z',
      {'schema_version': 1, 'generated_at': '2099-01-01T00:00:00Z'},
    ]) {
      final d = data((_) async => ok(bad));
      await d.loadLocal();
      final before = d.politicsDate;
      await d.refresh();
      expect(d.politicsDate, before);
      expect(d.politics.polls, isNotEmpty);
    }
  });

  test('damaged saved file does not stop the start', () async {
    File('${folder.path}/politik.json').writeAsStringSync('{');
    final d = data((_) async => http.Response('', 500));
    await d.loadLocal();
    expect(d.politics.polls, isNotEmpty);
  });

  test('only the fixed addresses are requested, without parameters', () async {
    final asked = <Uri>[];
    final d = data((r) async {
      asked.add(r.url);
      expect(r.method, 'GET');
      expect(r.body, isEmpty);
      return http.Response('', 404);
    });
    await d.loadLocal();
    await d.refresh();
    expect(asked.map((u) => '$u').toSet(), {for (final n in ['politik', 'aktuell', 'wirtschaft', 'arbeit', 'software', 'ki', 'ki_stellen', 'ki_entlassungen', 'haushalt', 'gewinne', 'steuerlast', 'unternehmen', 'rente', 'verteilung', 'schulden', 'parteien', 'leistungen']) '$siteUrl/data/$n.json'});
  });

  test('votes on a rejection are turned around', () async {
    final d = data((_) async => http.Response('', 404));
    await d.loadLocal();
    const t = Texts(Lang.de);
    final poll = d.politics.polls.firstWhere((p) => p.title.startsWith('Abschlagsfreie Rente nach 45'));
    final linke = poll.parties.firstWhere((p) => p.key == 'linke');
    expect(poll.inverted, true);
    expect(linke.votes.no, greaterThan(50)); // "no" to the rejection ...
    expect(poll.positionOf(linke).text(t), 'geschlossen dafür'); // ... is "for" the motion
    expect(poll.positionOf(linke).text(const Texts(Lang.en)), 'all for');
    expect(poll.titleIn(t), endsWith('(Antrag der Linken)'));
    expect(poll.sourceTitle, contains('Ablehnung'));
    expect(poll.passed, false);
    expect(poll.resultText(t), 'Antrag abgelehnt');
    expect(poll.parties.map((p) => p.key).first, 'union');
  });

  test('search and filters', () async {
    final d = data((_) async => http.Response('', 404));
    await d.loadLocal();
    final p = d.politics;
    expect(p.search().length, p.polls.length);
    expect(p.search(text: 'KRYPTO').single.passed, false);
    expect(p.search(text: 'xyzabc'), isEmpty);
    expect(p.search(passed: true).length + p.search(passed: false).length, p.polls.length);
    expect(p.search(topic: 'Verkehr'), isNotEmpty);
    expect(p.search(text: 'pension'), isNotEmpty); // English works too
    final renters = p.search(groups: {'rent'});
    expect(renters.length, lessThan(p.polls.length ~/ 2));
    expect(renters.every((x) => x.affects.contains('rent') || x.affects.contains('all')), true);
    expect(d.current.upcoming(DateTime(2100)), isEmpty);
  });

  test('every name in the data has an English translation', () async {
    final d = data((_) async => http.Response('', 404));
    await d.loadLocal();
    final names = {
      ...d.politics.topics,
      for (final p in d.politics.polls) ...[for (final x in p.parties) if (!{'CDU/CSU', 'AfD', 'SPD'}.contains(x.name)) x.name],
      for (final c in d.debt.countries) c.name,
    };
    expect([for (final n in names) if (!Texts.knows(n)) n], isEmpty);
    expect([for (final p in d.politics.polls) if (p.titleEn == null) p.title], isEmpty);
    expect([for (final p in d.politics.polls) if ((p.effect == null) != (p.effectEn == null)) p.title], isEmpty);
    final known = {'all', for (final x in traits) x.key};
    expect({for (final p in d.politics.polls) ...p.affects}.difference(known), isEmpty);
    for (final x in traits) {
      expect(d.politics.polls.any((p) => p.affects.contains(x.key)), true, reason: x.key); // no empty choice
    }
  });

  test('parties: all topics in both languages, similar space for each', () async {
    final d = data((_) async => http.Response('', 404));
    await d.loadLocal();
    expect(d.parties.list.map((p) => p.key), ['union', 'afd', 'spd', 'gruene', 'linke', 'bsw', 'fdp']);
    final groups = {for (final x in d.politics.polls.first.parties) x.key}..remove('fraktionslos');
    expect({for (final p in d.parties.list) if (p.inBundestag) p.key}, groups);
    for (final p in d.parties.list) {
      expect(p.points.keys, d.parties.topics.map((x) => x.key));
      expect(p.points.values.join().length, inInclusiveRange(600, 950), reason: p.name);
      expect(p.url, startsWith('https://'));
    }
  });

  test('profile: saved only on request, language always', () async {
    final file = File('${folder.path}/settings.json');
    final p = Profile(folder: folder)..toggle('rent')..toggle('kids')..toggle('kids');
    expect(p.chosen, {'rent'});
    expect(file.readAsStringSync(), '{}');
    p.lang = Lang.en;
    p.remember = true;
    final next = Profile(folder: folder);
    await next.load();
    expect((next.lang, next.remember), (Lang.en, true));
    expect(next.chosen, {'rent'});
    next.remember = false;
    expect(file.readAsStringSync(), isNot(contains('rent')));
    file.writeAsStringSync('{"lang": 3, "traits": ["rent", "unknown"]');
    final broken = Profile(folder: folder);
    await broken.load();
    expect(broken.chosen, isEmpty);
  });

  test('groups from the benefits check', () {
    expect(traitsOf(const BenefitInput(age: 34, children: [3], situation: {'unemployed'}, coldRent: 600)), {'jobless', 'kids', 'rent'});
    expect(traitsOf(const BenefitInput(age: 72, housing: Housing.own, pension: 1200)), {'retired', 'own'});
    expect(traitsOf(const BenefitInput(age: 20, housing: Housing.none, situation: {'student'})), {'study', 'young'});
  });

  test('parliament: one seat per member, left to right', () {
    final seats = seatPositions(630);
    expect(seats.length, 630);
    expect(seats.first.$1, 0);
    expect(seats.last.$1, closeTo(3.14159, 0.001));
    expect(seats.every((s) => s.$2 >= 0.42 && s.$2 <= 1), true);
    expect(seatPositions(1).length, 1);
  });

  test('budget: groups add up to the totals, unknown groups are refused', () async {
    final d = data((_) async => http.Response('', 404));
    await d.loadLocal();
    final b = d.budget;
    double sum(List<BudgetGroup> groups, int i) => groups.fold(0, (s, g) => s + g.values[i]!);
    expect(sum(b.spending, b.detailed), closeTo(b.spendingTotal[b.detailed], b.spendingTotal[b.detailed] * 0.01)); // published at different times
    expect(sum(b.revenue, b.years.length - 1), closeTo(b.revenueTotal.last, 1));
    expect(b.deflator.last, 100);
    final changed = json('haushalt');
    ((changed['spending'] as List).first as Map)['key'] = 'moon';
    expect(() => Budget.fromJson(changed), throwsFormatException);
  });

  test('income: after inflation, first year 100', () async {
    final d = data((_) async => http.Response('', 404));
    await d.loadLocal();
    final g = d.generations;
    expect([g.wage.first, g.pension.first, g.perPerson.first], everyElement(100));
    expect(g.wageMonth.last, inInclusiveRange(3500, 6000));
    expect(g.wageMonth.last, greaterThan(2 * g.pensionMonth.last * 0.9));
    final c = d.companies;
    expect(c.grown('wages').first, 0);
    expect(c.ofTurnover('turnover'), 100);
    expect(c.boardRatio.last, isNotNull);
    expect([c.shares.first, c.profits.first], everyElement(100));
    expect(d.profits.small.last, inInclusiveRange(1, 15));
    expect(d.burden.taxes['vat']!.first, greaterThan(d.burden.taxes['vat']!.last));
  });

  test('debt figures', () async {
    final d = data((_) async => http.Response('', 404));
    await d.loadLocal();
    final usa = d.debt.byCode('USA');
    expect(usa.debtUsd, closeTo(usa.debt.last!, usa.debt.last! * 0.01)); // both in US dollars
    expect(d.debt.sorted(const Texts(Lang.en)).last.eu, false);
    expect(d.debt.countries.where((c) => c.eu).length, 27);
  });

  test('jobs at AI companies may have a single month, layoffs add up', () async {
    final d = data((_) async => http.Response('', 404));
    await d.loadLocal();
    final jobs = json('ki_stellen');
    jobs['jobs'] = [(jobs['jobs'] as List).first];
    expect(AiJobs.fromJson(jobs).months.periods, ['2027-01']);
    final layoffs = json('ki_entlassungen');
    layoffs['layoffs'] = [for (final r in layoffs['layoffs'] as List) if (((r as Map)['period'] as String).compareTo('2026-11') <= 0) r];
    final l = AiLayoffs.fromJson(layoffs);
    expect([l.soFar('ai'), l.soFar('ai', back: 1), l.soFar('ai', back: 2)], [142393, 54694, null]); // as published by Challenger
    expect(l.shares.last, closeTo(27.9, 0.05));
  });
}
