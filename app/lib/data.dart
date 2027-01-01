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

import 'budget_texts.dart';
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

  /// [least]: a series that has just begun may have a single period.
  factory Series.fromRows(Object? rows, List<String> keys, {int least = 2}) {
    final list = (rows! as List).cast<Json>();
    if (list.length < least) throw const FormatException('series too short');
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
      income = Series.fromRows(j['income'], ['wages', 'pensions', 'prices']),
      gdpYears = Series.fromRows(j['gdp_years'], ['total', 'person']),
      allVacancies = Series.fromRows(j['all_vacancies'], ['value']),
      labour = Series.fromRows(j['labour'], ['unemployed', 'vacancies']);

  final Series growth, inflation, labour;

  /// Four quarters each, for the latest change of real wages.
  final Series income;

  /// GDP after inflation, 2015 = 100: `total` and per `person`.
  final Series gdpYears;

  /// From a survey of companies, so including those the employment agency never hears of.
  final Series allVacancies;

  /// Wages after inflation, four quarters compared with the four a year earlier, in percent.
  double get realWages {
    double change(String key) {
      final v = income.values[key]!;
      return v.last! / v[v.length - 5]!;
    }

    return (change('wages') / change('prices') - 1) * 100;
  }
}

List<double?> _doubles(Object? list) => [for (final v in list! as List) (v as num?)?.toDouble()];
List<double> _all(Object? list) => [for (final v in list! as List) (v as num).toDouble()];

/// People at work, unemployed and vacancies, working hours, occupations and an estimate until 2050.
class Work {
  Work.fromJson(Json j) : this._(Series.fromRows(j['market'], ['employed', 'unemployed', 'vacancies']), j['latest'] as Json, j['hours'] as Json, j['occupations'] as Json, j['outlook'] as Json);

  Work._(this.market, Json latest, Json hours, Json occupations, Json outlook)
    : month = latest['period'] as String,
      unemployed = (latest['unemployed'] as num).toDouble(),
      vacancies = (latest['vacancies'] as num).toDouble(),
      insured = ((latest['insured'] as Json)['value'] as num).toDouble(),
      allVacancies = ((latest['all_vacancies'] as Json)['value'] as num).toDouble(),
      allVacanciesPeriod = (latest['all_vacancies'] as Json)['period'] as String,
      hourYears = _strings(hours['years']),
      hours = _all(hours['person']),
      totalHours = _all((hours['total'] as Json)['billion']),
      weekYears = _strings((hours['week'] as Json)['years']),
      fullTime = _all((hours['week'] as Json)['full']),
      partTime = _all((hours['week'] as Json)['part']),
      partTimeShare = _all((hours['week'] as Json)['share']),
      jobYear = '${occupations['year']}',
      jobs = {
        for (final area in (occupations['areas'] as List).cast<Json>())
          area['key'] as String: {for (final g in (area['groups'] as List).cast<Json>()) g['key'] as String: (g['value'] as num).toDouble()},
      },
      automatable = {
        for (final area in (occupations['areas'] as List).cast<Json>())
          for (final g in (area['groups'] as List).cast<Json>()) g['key'] as String: (g['automatable'] as num).toDouble(),
      },
      automationYear = '${occupations['automation_year']}',
      outlook = Outlook.fromJson(outlook) {
    if (this.hours.length != hourYears.length || [fullTime, partTime, partTimeShare].any((v) => v.length != weekYears.length) || jobs.isEmpty) {
      throw const FormatException('work: lengths differ');
    }
  }

  static List<String> _strings(Object? list) => [for (final v in list! as List) '$v'];

  /// Per quarter since 2000, seasonally adjusted, in persons and vacancies.
  final Series market;

  /// The latest month, not adjusted.
  final String month;
  final double unemployed, vacancies;

  /// Employees with social insurance, and all vacancies according to a survey of companies.
  final double insured, allVacancies;
  final String allVacanciesPeriod;

  /// Hours a year per person at work since 1970, and all of them together since 1991 in billions.
  final List<String> hourYears;
  final List<double> hours, totalHours;

  /// Usual hours a week, and the share of people in part-time work in percent.
  final List<String> weekYears;
  final List<double> fullTime, partTime, partTimeShare;

  /// Thousands of people by area and group of occupations.
  final String jobYear;
  final Map<String, Map<String, double>> jobs;

  /// Share of the tasks in each group that machines or programs could have done in [automationYear], in percent.
  final Map<String, double> automatable;
  final String automationYear;

  final Outlook outlook;
}

/// People at work in thousands: what is known, and an estimate for three levels of immigration.
class Outlook {
  Outlook.fromJson(Json j) : this._('${j['last_known']}', j['past'] as Json, [for (final y in j['years'] as List) '$y'], j);

  Outlook._(this.lastKnown, Json past, List<String> future, Json j)
    : years = [for (final y in past['years'] as List) '$y', ...future.skip(1)],
      past = [..._all(past['values']), for (var i = 1; i < future.length; i++) null],
      scenarios = {
        for (final key in ['high', 'middle', 'none']) key: [for (var i = 1; i < (past['values'] as List).length; i++) null, ..._all(j[key])],
      },
      leaving = (j['leaving'] as num) * 1000.0,
      entering = (j['entering'] as num) * 1000.0,
      later = (j['later'] as num) * 1000.0,
      migrationYear = '${(j['migration'] as Json)['year']}',
      migration = ((j['migration'] as Json)['value'] as num).toDouble() {
    if (future.first != lastKnown || !years.contains(soon) || [this.past, ...scenarios.values].any((v) => v.length != years.length)) {
      throw const FormatException('outlook: lengths differ');
    }
  }

  final String lastKnown;
  final List<String> years;
  final List<double?> past;
  final Map<String, List<double?>> scenarios;

  /// Ten years after the last known one.
  String get soon => '${int.parse(lastKnown) + 10}';
  double at(String scenario, String year) => scenarios[scenario]![years.indexOf(year)]!;

  /// People who turn 67 and 20 within these ten years, and how many more would work if older people went on working longer.
  final double leaving, entering, later;

  /// People who came less those who left, in the latest year.
  final String migrationYear;
  final double migration;
}

/// Software development: unemployed and registered vacancies, and job postings in Germany and the USA.
class Software {
  Software.fromJson(Json j) : months = Series.fromRows(j['months'], ['unemployed', 'vacancies', 'all_unemployed', 'all_vacancies']), postings = Series.fromRows(j['postings'], ['de_software', 'us_software', 'de_total', 'us_total']);

  final Series months;

  /// February 2020 = 100.
  final Series postings;

  /// Unemployed per vacancy, in software development or in [all] occupations.
  List<double> ratio({bool all = false}) => [
    for (var i = 0; i < months.periods.length; i++) months.values[all ? 'all_unemployed' : 'unemployed']![i]! / months.values[all ? 'all_vacancies' : 'vacancies']![i]!,
  ];
}

/// How good AI systems are: always the best one released until each month.
class AiProgress {
  AiProgress.fromJson(Json j)
    : tests = Series.fromRows(j['tests'], ['science', 'math']),
      tasks = Series.fromRows(j['tasks'], ['hours']),
      experts = (j['experts'] as num).toDouble();

  /// Tasks solved, in percent; empty until the first system was tested.
  final Series tests;

  /// Length of the software tasks that are solved half of the time, in hours of human work.
  final Series tasks;

  /// People with a doctorate on the questions about science, in percent.
  final double experts;
}

/// Open jobs at OpenAI and Anthropic, counted once a month since January 2027.
class AiJobs {
  AiJobs.fromJson(Json j)
    : months = Series.fromRows(j['jobs'], ['openai', 'openai_all', 'anthropic', 'anthropic_all'], least: 1),
      day = ((j['jobs'] as List).last as Json)['day'] as String;

  /// Postings for software developers, and with `_all` the postings of the whole company.
  final Series months;

  /// Day of the latest count.
  final String day;
}

/// Layoffs announced in the USA: those companies explain with AI, and all.
class AiLayoffs {
  AiLayoffs.fromJson(Json j) : months = Series.fromRows(j['layoffs'], ['ai', 'all']);

  final Series months;

  /// In percent of all announced layoffs.
  List<double> get shares => [for (var i = 0; i < months.periods.length; i++) months.values['ai']![i]! / months.values['all']![i]! * 100];

  /// Sum from January to the latest month, or the same months [back] years earlier; null if some are missing.
  double? soFar(String key, {int back = 0}) {
    final last = months.periods.last;
    final year = '${int.parse(last.substring(0, 4)) - back}';
    final found = [for (final (i, p) in months.periods.indexed) if (p.startsWith(year) && p.substring(5).compareTo(last.substring(5)) <= 0) months.values[key]![i]!];
    return found.length == int.parse(last.substring(5)) ? found.reduce((a, b) => a + b) : null;
  }
}

/// Costs of companies without banks and insurers, dividends and board pay of the DAX companies, and share prices.
class Companies {
  Companies.fromJson(Json j) : this._('${j['price_year']}', j['costs'] as Json, j['dividends'] as Json, j['board'] as Json, j['shares'] as Json);

  static List<String> _years(Json j) => [for (final y in j['years'] as List) '$y'];

  Companies._(this.priceYear, Json costs, Json dividends, Json board, Json shares)
    : costYears = _years(costs),
      costs = {for (final key in ['turnover', 'purchases', 'wages', 'wear', 'surplus', 'interest', 'taxes', 'payouts']) key: _all(costs[key])},
      dividendYears = _years(dividends),
      dividends = _all(dividends['billion']),
      latestDividend = (dividends['latest_billion'] as num).toDouble(),
      latestDividendYear = '${dividends['latest']}',
      boardYears = _years(board),
      boardRatio = _doubles(board['ratio']),
      firstPay = (board['first_pay'] as num).toDouble(),
      pay = (board['pay'] as num).toDouble(),
      members = board['members'] as int,
      payGrowth = (board['growth'] as num).toDouble(),
      wageGrowth = (board['wage_growth'] as num).toDouble(),
      shareYears = _years(shares),
      shares = _all(shares['shares']),
      profits = _all(shares['profits']) {
    if (this.costs.values.any((v) => v.length != costYears.length) ||
        this.dividends.length != dividendYears.length ||
        boardRatio.length != boardYears.length ||
        [this.shares, profits].any((v) => v.length != shareYears.length)) {
      throw const FormatException('companies: lengths differ');
    }
  }

  /// All amounts are at the prices of this year.
  final String priceYear;

  /// Billions of euros a year. `surplus` is what is left before interest and taxes, `payouts` go to the owners.
  final List<String> costYears;
  final Map<String, List<double>> costs;

  /// Change of [key] since the first year in percent.
  List<double> grown(String key) => [for (final v in costs[key]!) (v / costs[key]!.first - 1) * 100];

  /// [key] in percent of the turnover of the last year.
  double ofTurnover(String key) => costs[key]!.last / costs['turnover']!.last * 100;

  /// Billions of euros paid by the DAX companies; [latestDividend] in current prices.
  final List<String> dividendYears;
  final List<double> dividends;
  final double latestDividend;
  final String latestDividendYear;

  /// Pay of a board member as a multiple of an employee; not every year was published.
  final List<String> boardYears;
  final List<double?> boardRatio;

  /// Average pay in euros in the first and the last year, and the growth since then in percent after inflation.
  final double firstPay, pay, payGrowth, wageGrowth;
  final int members;

  /// 1970 = 100, after inflation. Share prices without dividends.
  final List<String> shareYears;
  final List<double> shares, profits;
}

/// Children and older people per 100 of working age, for one age limit.
class AgeGroups {
  AgeGroups.fromJson(Json j) : young = _all(j['young']), old = _all(j['old']), low = (j['low'] as num).toDouble(), high = (j['high'] as num).toDouble();

  final List<double> young, old;

  /// Range of the total in the last year, depending on the assumptions.
  final double low, high;

  List<double> get total => [for (final (i, v) in young.indexed) v + old[i]];
}

/// Age groups since 1960 with a projection, and output, wages and pensions since 1970.
class Generations {
  Generations.fromJson(Json j) : this._(j['people'] as Json, j['long'] as Json);

  Generations._(Json people, Json long)
    : peopleYears = [for (final y in people['years'] as List) '$y'],
      lastKnown = '${people['last_known']}',
      ages = {for (final limit in [65, 67]) limit: AgeGroups.fromJson(people['$limit'] as Json)},
      years = [for (final y in long['years'] as List) '$y'],
      perPerson = _all(long['gdp_person']),
      perWorker = _all(long['gdp_worker']),
      wage = _all(long['wage']),
      pension = _all(long['pension']),
      wageMonth = _all(long['wage_month']),
      pensionMonth = _all(long['pension_month']),
      labourShare = _all(long['labour_share']) {
    if (ages.values.any((a) => a.young.length != peopleYears.length || a.old.length != peopleYears.length) ||
        [perPerson, perWorker, wage, pension, wageMonth, pensionMonth, labourShare].any((v) => v.length != years.length) ||
        !peopleYears.contains(lastKnown)) {
      throw const FormatException('generations: lengths differ');
    }
  }

  final List<String> peopleYears, years;
  final String lastKnown;
  final Map<int, AgeGroups> ages;

  /// After inflation, 1970 = 100. The last one is the share of labour in output, in percent.
  final List<double> perPerson, perWorker, wage, pension, labourShare;

  /// Euros a month before tax at the prices of the last year, West Germany until 1990.
  final List<double> wageMonth, pensionMonth;

  double people(List<double> values, String year) => values[peopleYears.indexOf(year)];
  double at(List<double> values, String year) => values[years.indexOf(year)];
}

/// Percent that belong to the poorer half, those in between, and the top; [next] are the 9 % below the richest 1 %.
class Split {
  const Split(this.half, this.middle, this.top, [this.next]);
  Split.fromJson(Json j) : half = (j['half'] as num).toDouble(), middle = (j['middle'] as num).toDouble(), top = (j['top'] as num).toDouble(), next = null;

  final double half, middle, top;
  final double? next;

  List<double> get all => [half, middle, ?next, top];
}

/// Shares of adults in wealth or income, in percent, for every year.
class PeopleShares {
  PeopleShares.fromJson(Json j) : years = [for (final y in j['years'] as List) '$y'], half = _all(j['half']), middle = _all(j['middle']), next = _all(j['next']), top = _all(j['top']) {
    if ([half, middle, next, top].any((v) => v.length != years.length)) throw const FormatException('shares of people: lengths differ');
  }

  final List<String> years;
  final List<double> half, middle, next, top;

  Split get latest => Split(half.last, middle.last, top.last, next.last);
}

/// How wealth, income and company profits are spread.
class Inequality {
  Inequality.fromJson(Json j) : this._(PeopleShares.fromJson(j['wealth'] as Json), PeopleShares.fromJson(j['income'] as Json), j['ecb'] as Json, j['survey'] as Json, j['companies'] as Json);

  Inequality._(this.wealth, this.income, Json ecb, Json survey, Json firms)
    : quarter = ecb['period'] as String,
      top10 = (ecb['top10'] as num).toDouble(),
      bottom50 = (ecb['bottom50'] as num).toDouble(),
      richHousehold = (ecb['top10_household'] as num).toDouble(),
      poorHousehold = (ecb['bottom50_household'] as num).toDouble(),
      medianHousehold = (ecb['median_household'] as num).toDouble(),
      surveyYear = '${survey['year']}',
      surveyHalf = (survey['half'] as num).toDouble(),
      surveyTop = (survey['top'] as num).toDouble(),
      firmYear = '${firms['year']}',
      firms = firms['count'] as int,
      largeFirms = firms['large_count'] as int,
      noProfit = (firms['no_profit'] as num).toDouble(),
      firmShares = Split.fromJson(firms['companies'] as Json),
      profitShares = Split.fromJson(firms['profits'] as Json);

  final PeopleShares wealth, income;

  /// European Central Bank: shares in percent, average and median wealth of households in euros.
  final String quarter;
  final double top10, bottom50, richHousehold, poorHousehold, medianHousehold;

  /// Household survey of the EU, incomes only.
  final String surveyYear;
  final double surveyHalf, surveyTop;

  /// Companies with a profit: below 15,000 euros, in between, and from 5 million euros.
  final String firmYear;
  final int firms, largeFirms;
  final Split firmShares, profitShares;

  /// Percent of all companies that made a loss.
  final double noProfit;
}

/// What the state spends on one purpose or takes in from one source, in billions of euros.
class BudgetGroup {
  BudgetGroup.fromJson(Json j, {required this.isSpending})
    : key = j['key'] as String,
      values = _doubles(j['values']),
      parts = [for (final p in j['parts'] as List? ?? const []) (key: (p as Json)['key'] as String, value: (p['value'] as num).toDouble())] {
    if (!(isSpending ? spendingTexts : revenueTexts).containsKey(key) || parts.any((p) => !partTexts.containsKey(p.key))) {
      throw FormatException('budget: unknown group in $key'); // a newer app knows it
    }
  }

  final bool isSpending;
  final String key;
  final List<double?> values;

  /// Of the last year with details.
  final List<({String key, double value})> parts;
}

class Budget {
  Budget.fromJson(Json j)
    : years = [for (final y in j['years'] as List) '$y'],
      detailed = (j['years'] as List).indexOf(j['detailed_year']),
      deflator = _all(j['deflator']),
      gdp = _all(j['gdp']),
      people = _all(j['people']),
      spendingTotal = _all(j['spending_total']),
      revenueTotal = _all(j['revenue_total']),
      investment = _all(j['investment']),
      wear = _all(j['wear']),
      spending = [for (final g in j['spending'] as List) BudgetGroup.fromJson(g as Json, isSpending: true)],
      revenue = [for (final g in j['revenue'] as List) BudgetGroup.fromJson(g as Json, isSpending: false)] {
    for (final list in [deflator, gdp, people, spendingTotal, revenueTotal, investment, wear, for (final g in [...spending, ...revenue]) g.values]) {
      if (list.length != years.length) throw const FormatException('budget: incomplete');
    }
    if (detailed < 10 || spending.any((g) => g.values[detailed] == null || g.values[detailed - 10] == null) || revenue.any((g) => g.values.contains(null))) {
      throw const FormatException('budget: values missing');
    }
  }

  final List<String> years;

  /// Index of the last year with spending by purpose.
  final int detailed;

  /// Billions of euros; price level with last year = 100; millions of people.
  final List<double> deflator, gdp, people, spendingTotal, revenueTotal, investment, wear;
  final List<BudgetGroup> spending, revenue;
}

/// Profits before tax of small (turnover below 50 million euros) and large companies.
class SizeProfits {
  SizeProfits.fromJson(Json j)
    : years = [for (final y in j['years'] as List) '$y'],
      priceYear = '${j['price_year']}',
      small = _margin(j, 'small'),
      large = _margin(j, 'large'),
      smallTotal = _real(j, 'small'),
      largeTotal = _real(j, 'large') {
    if ([small, large, smallTotal, largeTotal].any((l) => l.length != years.length)) throw const FormatException('profits: incomplete');
  }

  static List<double> _margin(Json j, String size) {
    final (profit, turnover) = (_all((j[size] as Json)['profit']), _all((j[size] as Json)['turnover']));
    return [for (final (i, p) in profit.indexed) p / turnover[i] * 100];
  }

  static List<double> _real(Json j, String size) {
    final deflator = _all(j['deflator']);
    return [for (final (i, p) in _all((j[size] as Json)['profit']).indexed) p / deflator[i] * 100];
  }

  final List<String> years;
  final String priceYear;

  /// Euros of profit per 100 euros of turnover.
  final List<double> small, large;

  /// Billions of euros at the prices of [priceYear].
  final List<double> smallTotal, largeTotal;
}

/// Taxes and contributions in percent of gross household income, for ten income groups.
class TaxBurden {
  TaxBurden.fromJson(Json j)
    : year = j['year'] as int,
      source = j['source'] as String,
      total = _all((j['total'] as Json)['groups']),
      taxes = {for (final x in j['taxes'] as List) (x as Json)['key'] as String: _all(x['groups'])} {
    const keys = {'vat', 'energy', 'tobacco', 'property', 'passed_on', 'income', 'social'};
    if (total.length != 10 || taxes.length != keys.length || !keys.every((k) => taxes[k]?.length == 10)) throw const FormatException('tax burden: incomplete');
  }

  final int year;
  final String source;
  final List<double> total;
  final Map<String, List<double>> taxes;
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
      people = _doubles(j['people']),
      deflator = _doubles(j['deflator']);

  final String code, name, currency;
  final bool eu;

  /// Debt in % of GDP; debt and GDP in billions of the national currency; GDP in billions
  /// of US dollars; millions of people; price level, last year = 100. The last value is always there.
  final List<double?> ratio, debt, gdp, gdpUsd, people, deflator;

  /// Amounts of all years at the prices of the last one.
  List<double?> real(List<double?> amounts) => [for (final (i, v) in amounts.indexed) v == null || deflator[i] == null ? null : v / deflator[i]! * 100];

  double get debtUsd => ratio.last! / 100 * gdpUsd.last!;
  double get debtPerPerson => debtUsd * 1000 / people.last!;
}

class Debt {
  Debt.fromJson(Json j)
    : years = [for (final y in j['years'] as List) '$y'],
      countries = [for (final c in j['countries'] as List) Country.fromJson(c as Json)],
      euRatio = ((j['eu_ratio'] as List).last as num).toDouble() {
    for (final c in countries) {
      for (final list in [c.ratio, c.debt, c.gdp, c.gdpUsd, c.people, c.deflator]) {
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
  final _work = _File('arbeit', Work.fromJson);
  final _software = _File('software', Software.fromJson);
  final _ai = _File('ki', AiProgress.fromJson);
  final _aiJobs = _File('ki_stellen', AiJobs.fromJson);
  final _aiLayoffs = _File('ki_entlassungen', AiLayoffs.fromJson);
  final _debt = _File('schulden', Debt.fromJson);
  final _budget = _File('haushalt', Budget.fromJson);
  final _profits = _File('gewinne', SizeProfits.fromJson);
  final _burden = _File('steuerlast', TaxBurden.fromJson);
  final _companies = _File('unternehmen', Companies.fromJson);
  final _generations = _File('rente', Generations.fromJson);
  final _inequality = _File('verteilung', Inequality.fromJson);
  final _parties = _File('parteien', Parties.fromJson);
  final _rules = _File('leistungen', (j) => BenefitRules(j['params'] as Json)..check(const BenefitInput(age: 40, coldRent: 500)));
  late final List<_File<Object>> _files = [_politics, _current, _economy, _work, _software, _ai, _aiJobs, _aiLayoffs, _budget, _profits, _burden, _companies, _generations, _inequality, _debt, _parties, _rules];

  Politics get politics => _politics.value!;
  Current get current => _current.value!;
  Economy get economy => _economy.value!;
  Work get work => _work.value!;
  Software get software => _software.value!;
  AiProgress get ai => _ai.value!;
  AiJobs get aiJobs => _aiJobs.value!;
  AiLayoffs get aiLayoffs => _aiLayoffs.value!;
  Debt get debt => _debt.value!;
  Budget get budget => _budget.value!;
  SizeProfits get profits => _profits.value!;
  TaxBurden get burden => _burden.value!;
  Companies get companies => _companies.value!;
  Generations get generations => _generations.value!;
  Inequality get inequality => _inequality.value!;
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
