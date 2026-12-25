/// Data of the app: the same files the website uses.
///
/// Each file comes with the app, so everything works without internet from the first start.
/// Newer versions are downloaded and kept on the phone. Only these six fixed addresses are
/// ever requested, and nothing the user enters is part of a request.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'rules.dart';
import 'texts.dart';

const siteUrl = 'https://kungfubrot.github.io/Durchblick';
const repoUrl = 'https://github.com/KungFuBrot/Durchblick';

typedef Json = Map<String, dynamic>;

// ---------------------------------------------------------------- politics

enum Side { pro, contra, abstain, absent }

class Votes {
  Votes(this.yes, this.no, this.abstain, this.absent);
  Votes.fromJson(Json j) : this(j['yes'] as int, j['no'] as int, j['abstain'] as int, j['no_show'] as int);

  final int yes, no, abstain, absent;

  /// Relative to the motion itself: a "yes" to its rejection counts as "against".
  Map<Side, int> sides({required bool inverted}) => {
    Side.pro: inverted ? no : yes,
    Side.contra: inverted ? yes : no,
    Side.abstain: abstain,
    Side.absent: absent,
  };
}

class PartyVotes {
  PartyVotes.fromJson(Json j) : key = j['key'] as String, name = j['name'] as String, votes = Votes.fromJson(j);

  final String key, name;
  final Votes votes;
}

enum Reading { direct, inverted, recommendation, unclear }

class Poll {
  Poll.fromJson(Json j)
    : date = j['date'] as String,
      title = j['title'] as String,
      titleEn = j['title_en'] as String?,
      sourceTitle = j['source_title'] as String?,
      affects = {...?(j['affects'] as List?)?.cast<String>()},
      effect = j['effect'] as String?,
      effectEn = j['effect_en'] as String?,
      summary = j['summary'] as String,
      accepted = j['accepted'] as bool,
      reading = Reading.values.byName(j['reading'] as String),
      topics = (j['topics'] as List).cast<String>(),
      total = Votes.fromJson(j['total'] as Json),
      parties = [for (final p in j['parties'] as List) PartyVotes.fromJson(p as Json)],
      url = j['url'] as String;

  final String date, title, summary, url;

  /// The title in the source, if this one names the motion instead of its rejection.
  final String? titleEn, sourceTitle;

  /// Groups of people it may concern (see `traits` in profile.dart), and a short neutral note.
  final Set<String> affects;
  final String? effect, effectEn;
  final bool accepted;
  final Reading reading;
  final List<String> topics;
  final Votes total;
  final List<PartyVotes> parties;

  bool get inverted => reading == Reading.inverted;

  /// Whether the motion itself passed.
  bool get passed => inverted ? !accepted : accepted;

  late final String searchText = '$title ${titleEn ?? ''} $summary ${topics.join(' ')} ${topics.map(const Texts(Lang.en).name).join(' ')}'.toLowerCase();

  String titleIn(Texts t) => t.german ? title : titleEn ?? title;

  String? effectIn(Texts t) => t.german ? effect : effectEn;

  String resultText(Texts t) {
    final word = passed ? t('angenommen', 'passed') : t('abgelehnt', 'rejected');
    return switch (reading) {
      Reading.direct => word[0].toUpperCase() + word.substring(1),
      Reading.inverted => t('Antrag $word', 'Motion $word'),
      Reading.recommendation || Reading.unclear => t('Empfehlung $word', 'Recommendation $word'),
    };
  }

  String explanation(Texts t) => switch (reading) {
    Reading.direct => '',
    Reading.inverted => t(
      'Abgestimmt wurde über die Empfehlung, den Antrag abzulehnen. Ein Ja im Bundestag war also ein Nein zum Antrag. Hier siehst du, wer für und gegen den Antrag selbst war.',
      'Parliament voted on a recommendation to reject the motion. So a yes in the Bundestag was a no to the motion. Here you see who was for and against the motion itself.',
    ),
    Reading.recommendation => t(
      'Abgestimmt wurde über die Empfehlung eines Ausschusses. „Dafür“ heißt: für die Empfehlung.',
      'Parliament voted on the recommendation of a committee. “For” means: for the recommendation.',
    ),
    Reading.unclear => t(
      'Abgestimmt wurde über die Ablehnung eines Antrags. „Dafür“ heißt hier: für die Ablehnung.',
      'Parliament voted on rejecting a motion. “For” here means: for the rejection.',
    ),
  };

  Position positionOf(PartyVotes party) => Position.of(party.votes.sides(inverted: inverted));
}

/// How a parliamentary group voted.
class Position {
  const Position(this.side, this.share);

  factory Position.of(Map<Side, int> sides) {
    const voted = [Side.pro, Side.contra, Side.abstain];
    final cast = voted.fold(0, (sum, s) => sum + sides[s]!);
    if (cast == 0) return const Position(null, 0);
    final best = voted.reduce((a, b) => sides[b]! > sides[a]! ? b : a);
    return Position(best, sides[best]! / cast);
  }

  /// What most of those present chose; null if nobody voted.
  final Side? side;
  final double share;

  bool get split => side != null && share <= 0.5;

  String text(Texts t) {
    if (side == null) return t('nicht abgestimmt', 'did not vote');
    if (split) return t('uneinheitlich', 'split');
    final word = sideName(side!, t);
    if (share == 1) return t('geschlossen $word', 'all $word');
    return share >= 0.9 ? t('fast alle $word', 'almost all $word') : t('mehrheitlich $word', 'mostly $word');
  }
}

String sideName(Side side, Texts t) => switch (side) {
  Side.pro => t('dafür', 'for'),
  Side.contra => t('dagegen', 'against'),
  Side.abstain => t('enthalten', 'abstained'),
  Side.absent => t('nicht abgestimmt', 'did not vote'),
};

class Politics {
  Politics.fromJson(Json j) : polls = [for (final p in j['polls'] as List) Poll.fromJson(p as Json)] {
    // Largest group first, the same order in every poll: neutral and easy to compare.
    if (polls.isEmpty) throw const FormatException('no polls');
    final size = {
      for (final p in polls.first.parties) p.key: p.votes.yes + p.votes.no + p.votes.abstain + p.votes.absent,
    };
    for (final poll in polls) {
      poll.parties.sort((a, b) => (size[b.key] ?? 0).compareTo(size[a.key] ?? 0));
    }
  }

  final List<Poll> polls;
  late final Set<String> topics = {for (final p in polls) ...p.topics};

  /// With [groups], only votes that may concern someone in one of them.
  List<Poll> search({String text = '', String? topic, bool? passed, Set<String>? groups}) {
    final words = text.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    return [
      for (final p in polls)
        if ((topic == null || p.topics.contains(topic)) &&
            (passed == null || p.passed == passed) &&
            (groups == null || p.affects.any((g) => g == 'all' || groups.contains(g))) &&
            words.every(p.searchText.contains))
          p,
    ];
  }
}

class NewsItem {
  NewsItem.fromJson(Json j)
    : title = j['title'] as String,
      text = j['text'] as String,
      url = j['url'] as String,
      date = j['date'] as String,
      topic = j['topic'] as String,
      kind = j['kind'] as String;

  final String title, text, url, date, topic, kind;
}

class Session {
  Session.fromJson(Json j)
    : committee = j['committee'] as String,
      date = j['date'] as String,
      time = j['time'] as String,
      url = j['url'] as String,
      public = j['public'] as bool;

  final String committee, date, time, url;
  final bool public;
}

class Current {
  Current.fromJson(Json j)
    : news = [for (final n in j['news'] as List) NewsItem.fromJson(n as Json)],
      sessions = [for (final s in j['sessions'] as List) Session.fromJson(s as Json)];

  final List<NewsItem> news;
  final List<Session> sessions;

  List<Session> upcoming(DateTime now) {
    final today = now.toIso8601String().substring(0, 10);
    return [for (final s in sessions) if (s.date.compareTo(today) >= 0) s];
  }
}

// ---------------------------------------------------------------- economy

/// Values over time. [values] has one list per series, all as long as [periods].
class Series {
  Series(this.periods, this.values);

  factory Series.fromRows(Object? rows, List<String> keys) {
    final list = (rows! as List).cast<Json>();
    if (list.length < 2) throw const FormatException('series too short');
    return Series(
      [for (final r in list) r['period'] as String],
      {for (final k in keys) k: [for (final r in list) (r[k] as num?)?.toDouble()]},
    );
  }

  final List<String> periods;
  final Map<String, List<double?>> values;

  double last(String key) => values[key]!.last!;
}

class Economy {
  Economy.fromJson(Json j)
    : growth = Series.fromRows(j['growth'], ['value']),
      inflation = Series.fromRows(j['inflation'], ['value']),
      income = Series.fromRows(j['income'], ['wages', 'profits', 'pensions', 'prices']),
      labour = Series.fromRows(j['labour'], ['unemployed', 'vacancies']);

  final Series growth, inflation, income, labour;

  /// Wages after inflation, four quarters compared with the four a year earlier, in percent.
  double get realWages {
    double change(String key) {
      final v = income.values[key]!;
      return v.last! / v[v.length - 5]!;
    }

    return (change('wages') / change('prices') - 1) * 100;
  }
}

class Country {
  Country.fromJson(Json j)
    : code = j['code'] as String,
      name = j['name'] as String,
      currency = j['currency'] as String,
      eu = j['eu'] as bool,
      ratio = _doubles(j['ratio']),
      debt = _doubles(j['debt']),
      gdp = _doubles(j['gdp']),
      gdpUsd = _doubles(j['gdp_usd']),
      people = _doubles(j['people']);

  static List<double?> _doubles(Object? list) => [for (final v in list! as List) (v as num?)?.toDouble()];

  final String code, name, currency;
  final bool eu;

  /// Debt in % of GDP; debt and GDP in billions of the national currency; GDP in billions
  /// of US dollars; millions of people. The last value is always there.
  final List<double?> ratio, debt, gdp, gdpUsd, people;

  double get debtUsd => ratio.last! / 100 * gdpUsd.last!;
  double get debtPerPerson => debtUsd * 1000 / people.last!;
}

class Debt {
  Debt.fromJson(Json j)
    : years = [for (final y in j['years'] as List) '$y'],
      countries = [for (final c in j['countries'] as List) Country.fromJson(c as Json)],
      euRatio = ((j['eu_ratio'] as List).last as num).toDouble() {
    for (final c in countries) {
      for (final list in [c.ratio, c.debt, c.gdp, c.gdpUsd, c.people]) {
        if (list.length != years.length || list.last == null) throw FormatException('incomplete: ${c.code}');
      }
    }
  }

  final List<String> years;
  final List<Country> countries;

  /// All EU countries together, last year.
  final double euRatio;

  Country byCode(String code) => countries.firstWhere((c) => c.code == code);
  List<Country> sorted(Texts t) => [...countries]..sort((a, b) => a.eu == b.eu ? t.compare(a.name, b.name) : (a.eu ? -1 : 1));
}

// ---------------------------------------------------------------- parties

class Party {
  Party.fromJson(Json j)
    : key = j['key'] as String,
      name = j['name'] as String,
      full = j['full'] as String,
      fullEn = j['full_en'] as String,
      votes = (j['votes'] as num).toDouble(),
      inBundestag = j['in_bundestag'] as bool,
      programme = j['programme'] as String,
      url = j['url'] as String,
      points = (j['points'] as Map).cast<String, String>(),
      pointsEn = (j['points_en'] as Map).cast<String, String>();

  final String key, name, full, fullEn, programme, url;

  /// Share of the second votes in the last federal election, in percent.
  final double votes;
  final bool inBundestag;
  final Map<String, String> points, pointsEn;

  String point(String topic, Texts t) => (t.german ? points : pointsEn)[topic]!;
}

class Parties {
  Parties.fromJson(Json j)
    : topics = [for (final x in j['topics'] as List) (key: (x as Json)['key'] as String, de: x['name'] as String, en: x['name_en'] as String)],
      list = [for (final p in j['parties'] as List) Party.fromJson(p as Json)] {
    for (final p in list) {
      for (final topic in topics) {
        if (p.points[topic.key] == null || p.pointsEn[topic.key] == null) throw FormatException('${p.key}: ${topic.key}');
      }
    }
  }

  /// The same topics for every party, in the same order.
  final List<({String key, String de, String en})> topics;

  /// By result in the last federal election.
  final List<Party> list;
}

// ---------------------------------------------------------------- loading

class _File<T> {
  _File(this.name, this.parse);

  final String name;
  final T Function(Json) parse;
  T? value;
  String date = '';

  /// Takes [text] over if it is valid and newer than what is shown.
  bool take(String text) {
    final json = jsonDecode(text) as Json;
    if (json['schema_version'] != 1) throw const FormatException('newer format: app update needed');
    final stamp = json['generated_at'] as String;
    if (value != null && stamp.compareTo(date) <= 0) return false;
    value = parse(json);
    date = stamp;
    return true;
  }
}

class AppData extends ChangeNotifier {
  AppData({http.Client? client, this.folder}) : _client = client ?? http.Client();

  final http.Client _client;

  /// Where newer files are kept. null: the app's own folder; not used in the browser preview.
  Directory? folder;

  final _politics = _File('politik', Politics.fromJson);
  final _current = _File('aktuell', Current.fromJson);
  final _economy = _File('wirtschaft', Economy.fromJson);
  final _debt = _File('schulden', Debt.fromJson);
  final _parties = _File('parteien', Parties.fromJson);
  final _rules = _File('leistungen', (j) => BenefitRules(j['params'] as Json)..check(const BenefitInput(age: 40, coldRent: 500)));
  late final List<_File<Object>> _files = [_politics, _current, _economy, _debt, _parties, _rules];

  Politics get politics => _politics.value!;
  Current get current => _current.value!;
  Economy get economy => _economy.value!;
  Debt get debt => _debt.value!;
  Parties get parties => _parties.value!;
  BenefitRules get rules => _rules.value!;
  String get politicsDate => _politics.date;
  String get economyDate => _economy.date;

  DateTime? _lastTry;
  Future<bool>? _running;

  /// Shows the data that came with the app or was saved last. Never needs internet.
  Future<void> loadLocal() async {
    if (!kIsWeb) folder ??= await getApplicationSupportDirectory();
    await Future.wait([
      for (final file in _files)
        () async {
          file.take(await rootBundle.loadString('assets/data/${file.name}.json'));
          try {
            final saved = File('${folder?.path}/${file.name}.json');
            if (folder != null && saved.existsSync()) file.take(await saved.readAsString());
          } on Object catch (e) {
            debugPrint('saved ${file.name}: $e'); // damaged or outdated: the built-in data stays
          }
        }(),
    ]);
    notifyListeners();
  }

  /// Downloads newer data. Returns false if not a single file could be reached.
  Future<bool> refresh() => _running ??= _refresh().whenComplete(() => _running = null);

  Future<void> refreshIfOld() async {
    final last = _lastTry;
    if (last == null || DateTime.now().difference(last) > const Duration(hours: 2)) await refresh();
  }

  Future<bool> _refresh() async {
    _lastTry = DateTime.now();
    var reached = 0;
    var changed = false;
    await Future.wait([
      for (final file in _files)
        () async {
          try {
            final response = await _client
                .get(Uri.parse('$siteUrl/data/${file.name}.json'))
                .timeout(const Duration(seconds: 20));
            if (response.statusCode != 200) return;
            reached++;
            final text = utf8.decode(response.bodyBytes);
            if (!file.take(text)) return;
            changed = true;
            if (folder != null) await File('${folder!.path}/${file.name}.json').writeAsString(text, flush: true);
          } on Object catch (e) {
            debugPrint('${file.name}: $e'); // no internet or a newer format: keep what we have
          }
        }(),
    ]);
    if (changed) notifyListeners();
    return reached > 0;
  }
}
