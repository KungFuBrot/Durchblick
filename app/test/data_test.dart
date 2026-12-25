import 'dart:convert';
import 'dart:io';

import 'package:durchblick/data.dart';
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

  test('only the five fixed addresses are requested, without parameters', () async {
    final asked = <Uri>[];
    final d = data((r) async {
      asked.add(r.url);
      expect(r.method, 'GET');
      expect(r.body, isEmpty);
      return http.Response('', 404);
    });
    await d.loadLocal();
    await d.refresh();
    expect(asked.map((u) => '$u').toSet(), {for (final n in ['politik', 'aktuell', 'wirtschaft', 'schulden', 'leistungen']) '$siteUrl/data/$n.json'});
  });

  test('votes on a rejection are turned around', () async {
    final d = data((_) async => http.Response('', 404));
    await d.loadLocal();
    final poll = d.politics.polls.firstWhere((p) => p.title.contains('abschlagsfreien Rente'));
    final linke = poll.parties.firstWhere((p) => p.key == 'linke');
    expect(poll.inverted, true);
    expect(linke.votes.no, greaterThan(50)); // "no" to the rejection ...
    expect(poll.positionOf(linke), 'geschlossen dafür'); // ... is "for" the motion
    expect(poll.passed, false);
    expect(poll.resultText, 'Antrag abgelehnt');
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
    expect(d.current.upcoming(DateTime(2100)), isEmpty);
  });

  test('debt figures', () async {
    final d = data((_) async => http.Response('', 404));
    await d.loadLocal();
    final usa = d.debt.byCode('USA');
    expect(usa.debtUsd, closeTo(usa.debt.last!, usa.debt.last! * 0.01)); // both in US dollars
    expect(d.debt.sorted.last.eu, false);
    expect(d.debt.countries.where((c) => c.eu).length, 27);
  });
}
