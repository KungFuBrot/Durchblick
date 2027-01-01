/// Work: people at work, unemployed and vacancies, working hours, occupations, an estimate
/// until 2050, software development, jobs at AI companies, layoffs attributed to AI, how fast AI improves, and what is known about jobs and AI.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'charts.dart';
import 'data.dart';
import 'texts.dart';
import 'ui.dart';

enum _View { market, hours, jobs, outlook, software, ai }

enum _Market { all, pair, change }

enum _Hours { year, week, share }

/// Areas of occupations and their groups; the website has the same in arbeit.js.
const jobAreas = {
  'office': ('Büro, Technik und IT', 'Office, technology and IT', 0),
  'service': ('Dienstleistung', 'Services', 2),
  'craft': ('Handwerk, Industrie und Transport', 'Crafts, industry and transport', 1),
  'farming': ('Landwirtschaft', 'Farming', 3),
};
const jobGroups = {
  'office': ('Büro, Verwaltung und Finanzen', 'Office, administration and finance', 'Sachbearbeitung, Buchhaltung, Einkauf, Personal, Geschäftsführung', 'Clerks, accounting, purchasing, personnel, management'),
  'technology': ('Technik und Forschung', 'Technology and research', 'Ingenieurberufe, Labor, Bauleitung, Produktionsleitung', 'Engineers, laboratories, site and production managers'),
  'it': ('IT', 'IT', 'Softwareentwicklung, Administration, Support', 'Software development, administration, support'),
  'sales': ('Verkauf, Gastronomie und persönliche Dienste', 'Sales, catering and personal services', 'Einzelhandel, Küche, Service, Friseursalon, Hausmeisterdienst', 'Shops, kitchens, waiting, hairdressing, caretaking'),
  'health': ('Gesundheit und Pflege', 'Health and care', 'Pflege, Arztpraxis, Therapie, auch Hilfe in der Kinderbetreuung', 'Nursing, medical practices, therapy, also childcare assistants'),
  'education': ('Bildung und Erziehung', 'Education', 'Schule, Kita, Hochschule', 'Schools, nurseries, universities'),
  'social': ('Soziales, Recht und Kultur', 'Social work, law and culture', 'Sozialarbeit, Justiz, Medien, Kunst', 'Social work, courts, media, art'),
  'cleaning': ('Reinigung und einfache Dienste', 'Cleaning and simple services', 'Gebäudereinigung, Müllabfuhr', 'Cleaning of buildings, waste collection'),
  'security': ('Sicherheit und Bundeswehr', 'Security and armed forces', 'Polizei, Feuerwehr, Wachdienst', 'Police, fire service, guards'),
  'craft': ('Handwerk und Facharbeit', 'Crafts and skilled trades', 'Bau, Metall, Kfz, Elektro, Bäckerei', 'Building, metal, vehicles, electrics, bakeries'),
  'industry': ('Maschinen, Lager und Fahren', 'Machines, storage and driving', 'Produktion, Montage, Lkw, Bus und Bahn', 'Production, assembly, lorries, buses and trains'),
  'farming': ('Land- und Forstwirtschaft', 'Farming and forestry', 'Ackerbau, Tierhaltung, Gartenbau', 'Crops, animals, gardening'),
};

class WorkPage extends StatefulWidget {
  const WorkPage(this.work, this.software, this.ai, this.aiJobs, this.aiLayoffs, {super.key});

  final Work work;
  final Software software;
  final AiProgress ai;
  final AiJobs aiJobs;
  final AiLayoffs aiLayoffs;

  @override
  State<WorkPage> createState() => _WorkPageState();
}

class _WorkPageState extends State<WorkPage> {
  _View _view = _View.market;
  _Market _market = _Market.all;
  _Hours _hours = _Hours.year;
  bool _ratio = false;
  bool _tests = true;
  bool _layoffShare = false;

  Work get _data => widget.work;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t('Arbeit', 'Work'))),
      body: ListView(
        key: PageStorageKey('work${_view.name}'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          Choice<_View>(
            selected: _view,
            options: {_View.market: t('Lage', 'Now'), _View.hours: t('Zeit', 'Hours'), _View.jobs: t('Berufe', 'Jobs'), _View.outlook: t('Zukunft', 'Future'), _View.software: 'IT', _View.ai: t('KI', 'AI')},
            onChanged: (v) => setState(() => _view = v),
          ),
          const SizedBox(height: 12),
          ...switch (_view) {
            _View.market => _marketView(t),
            _View.hours => _hoursView(t),
            _View.jobs => _jobsView(t),
            _View.outlook => _outlookView(t),
            _View.software => _softwareView(t),
            _View.ai => _aiView(t),
          },
        ],
      ),
    );
  }

  Widget _chips<T>(Map<T, String> options, T selected, ValueChanged<T> onChanged) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 8),
    child: Wrap(
      spacing: 8,
      children: [for (final MapEntry(key: value, value: name) in options.entries) ChoiceChip(label: Text(name), selected: value == selected, onSelected: (_) => setState(() => onChanged(value)))],
    ),
  );

  String _million(Texts t, double v, [int digits = 1]) => '${t.number(v / 1e6, digits)} ${t('Millionen', 'million')}';

  // ---------------------------------------------------------------- people at work, unemployed, vacancies

  List<Widget> _marketView(Texts t) {
    final (d, m) = (_data, _data.market);
    final lines = [('employed', t('Beschäftigte', 'At work'), 0), ('unemployed', t('Arbeitslose', 'Unemployed'), 1), ('vacancies', t('Offene Stellen', 'Vacancies'), 2)];
    final (all, change) = (_market == _Market.all, _market == _Market.change);
    List<double> grown(String key) => [for (final v in m.values[key]!) (v! / m.values[key]!.first! - 1) * 100];
    String now(String key) => t.change(grown(key).last);
    String per100(String key) => t.number(m.last(key) / m.last('employed') * 100, 1);
    (String, double) most(String key) {
      final high = m.values[key]!.nonNulls.reduce(math.max);
      return (t.quarterName(m.periods[m.values[key]!.indexOf(high)]), high);
    }

    final (peak, employed) = most('employed');
    final (worst, unemployed) = most('unemployed');
    final (best, vacancies) = most('vacancies');
    return [
      Heading(t('Beschäftigte, Arbeitslose und offene Stellen', 'People at work, unemployed and vacancies')),
      const SizedBox(height: 4),
      Text(change ? t('Veränderung seit Anfang 2000 in Prozent', 'Change since early 2000 in percent') : t('In Millionen', 'In millions'), style: mutedText),
      _chips({_Market.all: t('Alle drei', 'All three'), _Market.pair: t('Ohne Beschäftigte', 'Without people at work'), _Market.change: t('In Prozent', 'In percent')}, _market, (v) => _market = v),
      Panel(
        child: TrendChart(
          fromZero: true,
          events: ChartEvent.values,
          periods: m.periods,
          series: [for (final (key, name, color) in lines) if (_market != _Market.pair || key != 'employed') ChartSeries(name, Palette.series[color], change ? grown(key) : m.values[key]!)],
          format: change ? t.change : (v) => t.number(v / 1e6, v > 1e7 ? 1 : 2),
          unit: change ? 1 : 1e6,
          axisFormat: change ? t.change : (v, digits) => t.number(v / 1e6, digits),
          periodName: t.quarterName,
          label: t('Liniendiagramm: Beschäftigte, Arbeitslose und gemeldete offene Stellen seit 2000', 'Line chart: people at work, unemployed people and registered vacancies since 2000'),
        ),
      ),
      Explain(
        change
            ? t('Seit Anfang 2000: Beschäftigte ${now('employed')}, Arbeitslose ${now('unemployed')}, gemeldete offene Stellen ${now('vacancies')}. Am stärksten schwankt die Zahl der offenen Stellen.',
                'Since early 2000: people at work ${now('employed')}, unemployed ${now('unemployed')}, registered vacancies ${now('vacancies')}. The number of vacancies varies most.')
            : all
            ? t('Auf 100 Beschäftigte kommen zurzeit rund ${per100('unemployed')} Arbeitslose und ${per100('vacancies')} gemeldete offene Stellen. Die meisten Beschäftigten gab es im $peak: ${_million(t, employed)}. Im ${t.quarterName(m.periods.last)} waren es ${_million(t, m.last('employed'))}.',
                'For every 100 people at work there are about ${per100('unemployed')} unemployed and ${per100('vacancies')} registered vacancies. Most people were at work in $peak: ${_million(t, employed)}. In ${t.quarterName(m.periods.last)} there were ${_million(t, m.last('employed'))}.')
            : t('Je weiter die Linien auseinanderliegen, desto schwerer ist es, Arbeit zu finden. Im ${t.monthName(d.month)} kamen auf eine gemeldete Stelle ${t.number(d.unemployed / d.vacancies, 1)} Arbeitslose. Die meisten Arbeitslosen gab es im $worst (${_million(t, unemployed)}), die meisten Stellen im $best (${t.number((vacancies / 1e4).round() * 1e4)}).',
                'The further apart the lines are, the harder it is to find work. In ${t.monthName(d.month)} there were ${t.number(d.unemployed / d.vacancies, 1)} unemployed people for every registered vacancy. Unemployment was highest in $worst (${_million(t, unemployed)}), vacancies in $best (${t.number((vacancies / 1e4).round() * 1e4)}).'),
      ),
      Details([
        (
          t('Beschäftigte', 'People at work'),
          t('Alle, die in Deutschland arbeiten: Angestellte, Beamte, Minijobber und Selbstständige. ${_million(t, d.insured)} davon sind sozialversicherungspflichtig beschäftigt.',
              'Everyone who works in Germany: employees, civil servants, people in small jobs and the self-employed. ${_million(t, d.insured)} of them are employees with social insurance.'),
        ),
        (
          t('Arbeitslose', 'Unemployed'),
          t('Wer sich bei der Arbeitsagentur oder beim Jobcenter arbeitslos gemeldet hat. Anfang 2005 stieg die Zahl auch, weil seitdem frühere Sozialhilfeempfänger mitzählen.',
              'People registered as unemployed with the employment agency or job centre. In early 2005 the number also rose because former recipients of social assistance have been counted since then.'),
        ),
        (
          t('Offene Stellen', 'Vacancies'),
          t('Stellen, die Arbeitgeber der Bundesagentur für Arbeit melden. Nach einer Befragung der Betriebe waren es im ${t.quarterName(d.allVacanciesPeriod)} insgesamt rund ${_million(t, d.allVacancies)}. Die Linien sind um Schwankungen der Jahreszeiten bereinigt.',
              'Vacancies that employers report to the Federal Employment Agency. According to a survey of companies there were about ${_million(t, d.allVacancies)} in total in ${t.quarterName(d.allVacanciesPeriod)}. The lines are adjusted for the seasons.'),
        ),
        _eventNote(t),
        (t('Quellen', 'Sources'), t('Eurostat, Deutsche Bundesbank, Statistik der Bundesagentur für Arbeit.', 'Eurostat, Deutsche Bundesbank, statistics of the Federal Employment Agency.')),
      ]),
    ];
  }

  // ---------------------------------------------------------------- working hours

  List<Widget> _hoursView(Texts t) {
    final d = _data;
    final (year, share) = (_hours == _Hours.year, _hours == _Hours.share);
    String hours(double v) => t.number(v, 1);
    final least = d.partTime.reduce(math.min);
    final (first, last) = (d.weekYears.first, d.weekYears.last);
    return [
      Heading(t('Wie lange wird gearbeitet?', 'How long do people work?')),
      const SizedBox(height: 4),
      Text(
        switch (_hours) {
          _Hours.year => t('Gearbeitete Stunden im Jahr, Durchschnitt aller Beschäftigten', 'Hours worked per year, average of everyone at work'),
          _Hours.week => t('Gewöhnliche Stunden in der Woche', 'Usual hours per week'),
          _Hours.share => t('Anteil der Beschäftigten in Teilzeit', 'Share of people at work in part-time jobs'),
        },
        style: mutedText,
      ),
      _chips({_Hours.year: t('Im Jahr', 'Per year'), _Hours.week: t('In der Woche', 'Per week'), _Hours.share: t('Teilzeit', 'Part-time')}, _hours, (v) => _hours = v),
      Panel(
        child: TrendChart(
          fromZero: true,
          events: ChartEvent.values,
          periods: year ? d.hourYears : d.weekYears,
          series: [
            if (year) ChartSeries(t('Stunden im Jahr', 'Hours per year'), Palette.series[0], d.hours),
            if (_hours == _Hours.week) ...[ChartSeries(t('Vollzeit', 'Full-time'), Palette.series[0], d.fullTime), ChartSeries(t('Teilzeit', 'Part-time'), Palette.series[2], d.partTime)],
            if (share) ChartSeries(t('Anteil in Teilzeit', 'Share in part-time'), Palette.series[2], d.partTimeShare),
          ],
          format: share ? t.percent : (v) => t.number(v, year ? 0 : 1),
          axisFormat: share ? t.percent : t.number,
          periodName: (y) => y,
          label: t('Liniendiagramm: Arbeitszeit je Beschäftigten', 'Line chart: working hours per person'),
        ),
      ),
      Explain(switch (_hours) {
        _Hours.year => t(
          '1970 arbeitete ein Beschäftigter im Schnitt ${t.number(d.hours.first)} Stunden im Jahr, ${d.hourYears.last} waren es ${t.number(d.hours.last)}. Das sind ${t.percent((1 - d.hours.last / d.hours.first) * 100, 0)} weniger. Seit 1991 liegt das vor allem daran, dass mehr Menschen in Teilzeit arbeiten. Zusammen arbeiten alle trotzdem etwa so viel wie 1991, weil es mehr Beschäftigte gibt: ${hours(d.totalHours.last)} statt ${hours(d.totalHours.first)} Milliarden Stunden.',
          'In 1970 a person at work worked ${t.number(d.hours.first)} hours a year on average, in ${d.hourYears.last} it was ${t.number(d.hours.last)}. That is ${t.percent((1 - d.hours.last / d.hours.first) * 100, 0)} less. Since 1991 the main reason has been that more people work part-time. Together they still work about as much as in 1991, because more people are at work: ${hours(d.totalHours.last)} instead of ${hours(d.totalHours.first)} billion hours.',
        ),
        _Hours.week => t(
          'Eine Vollzeitwoche hatte $first im Schnitt ${hours(d.fullTime.first)} Stunden, $last waren es ${hours(d.fullTime.last)}. Wer in Teilzeit arbeitet, kommt heute auf ${hours(d.partTime.last)} Stunden. Am wenigsten waren es ${d.weekYears[d.partTime.indexOf(least)]} mit ${hours(least)}.',
          'A full-time week had ${hours(d.fullTime.first)} hours on average in $first and ${hours(d.fullTime.last)} in $last. People in part-time jobs work ${hours(d.partTime.last)} hours today. The lowest figure was ${hours(least)} in ${d.weekYears[d.partTime.indexOf(least)]}.',
        ),
        _Hours.share => t(
          '$first arbeiteten ${t.number(d.partTimeShare.first)} von 100 Beschäftigten in Teilzeit, $last waren es ${t.number(d.partTimeShare.last)}. Deshalb sinkt der Durchschnitt aller Arbeitsstunden, obwohl sich eine Vollzeitwoche nur wenig verkürzt hat.',
          'In $first, ${t.number(d.partTimeShare.first)} of 100 people at work had part-time jobs, in $last it was ${t.number(d.partTimeShare.last)}. That is why the average of all working hours falls, although a full-time week has only become a little shorter.',
        ),
      }),
      Details([
        (
          t('Im Jahr', 'Per year'),
          t('Tatsächlich gearbeitete Stunden, mit Überstunden, ohne Urlaub, Feiertage und Krankheit. Bis 1990 Westdeutschland, danach ganz Deutschland.',
              'Hours actually worked, with overtime, without holidays and sick leave. Western Germany until 1990, then all of Germany.'),
        ),
        (
          t('In der Woche', 'Per week'),
          t('Gewöhnliche Stunden im Hauptberuf, nach Angaben der Befragten von 20 bis 64 Jahren. Die Befragung wurde mehrmals umgestellt, zuletzt 2020 und 2021. Kleine Sprünge können daran liegen.',
              'Usual hours in the main job, as stated by people aged 20 to 64. The survey was changed several times, most recently in 2020 and 2021. Small jumps may be due to that.'),
        ),
        _eventNote(t),
        (t('Quellen', 'Sources'), t('Eurostat, OECD (bis 1990).', 'Eurostat, OECD (until 1990).')),
      ]),
    ];
  }

  // ---------------------------------------------------------------- occupations

  List<Widget> _jobsView(Texts t) {
    final d = _data;
    double sum(Iterable<double> values) => values.fold(0, (a, b) => a + b);
    final total = sum(d.jobs.values.map((g) => sum(g.values)));
    final areas = [for (final MapEntry(:key, :value) in d.jobs.entries) (jobAreas[key]!, sum(value.values) / total * 100)];
    final groups = [
      for (final MapEntry(key: area, value: list) in d.jobs.entries)
        for (final MapEntry(:key, :value) in list.entries) (jobGroups[key]!, value, Palette.series[jobAreas[area]!.$3], d.automatable[key]!),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    final ranking = [...groups]..sort((a, b) => b.$4.compareTo(a.$4));
    String named(int i) => '${t(ranking[i].$1.$1, ranking[i].$1.$2)} (${t('etwa', 'about')} ${t.percent(ranking[i].$4, 0)})';
    final low = ranking.length - 1;
    String share(String area) => t.number(sum(d.jobs[area]!.values) / total * 100);
    final largest = groups.first;
    return [
      Heading(t('Was arbeiten die Menschen?', 'What do people do for a living?')),
      const SizedBox(height: 4),
      Text(t('Beschäftigte nach ihrer Tätigkeit, ${d.jobYear}', 'People at work by occupation, ${d.jobYear}'), style: mutedText),
      const SizedBox(height: 12),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SplitBars(
              groups: [for (final (area, _) in areas) (t(area.$1, area.$2), Palette.series[area.$3])],
              rows: [(t('Alle Beschäftigten ${d.jobYear}', 'Everyone at work, ${d.jobYear}'), [for (final (_, percent) in areas) percent])],
              named: const [],
              format: (v) => t.percent(v, 0),
            ),
            const SizedBox(height: 8),
            for (final (names, value, color, automatable) in groups)
              _JobBar(name: t(names.$1, names.$2), examples: t(names.$3, names.$4), value: '${t.number(value / 1000, 1)} ${t('Mio.', 'm')}', share: t.percent(value / total * 100, 0), part: value / largest.$2, color: color, automatable: automatable),
          ],
        ),
      ),
      Explain(
        t('Von 100 Beschäftigten arbeiten rund ${share('office')} in Büro, Technik oder IT, ${share('service')} in Dienstleistungen wie Verkauf, Pflege und Schule, und ${share('craft')} in Handwerk, Industrie und Transport. Die größte Gruppe ist ${largest.$1.$1} mit ${t.number(largest.$2 / 1000, 1)} Millionen Menschen.',
            'Of 100 people at work, about ${share('office')} work in offices, technology or IT, ${share('service')} in services such as sales, care and schools, and ${share('craft')} in crafts, industry and transport. The largest group is ${largest.$1.$2} with ${t.number(largest.$2 / 1000, 1)} million people.'),
      ),
      Text(
        t('Automatisierbar heißt: Für diesen Anteil der Tätigkeiten gab es ${d.automationYear} schon Maschinen oder Programme, die sie ganz übernehmen könnten. Besonders hoch ist er bei ${named(0)} und ${named(1)}, besonders niedrig bei ${named(low - 1)} und ${named(low)}. Das heißt nicht, dass diese Stellen wegfallen. Oft ist menschliche Arbeit billiger, flexibler oder besser.',
            'Automatable means: for this share of the tasks there were already machines or programs in ${d.automationYear} that could do them completely. It is especially high in ${named(0)} and ${named(1)}, and especially low in ${named(low - 1)} and ${named(low)}. This does not mean that these jobs will disappear. Often human work is cheaper, more flexible or better.'),
        style: const TextStyle(fontSize: 15.5, height: 1.5),
      ),
      const SizedBox(height: 14),
      Details(title: t('Wie automatisierbar berechnet ist', 'How automatable is calculated'), [
        (
          t('Quelle', 'Source'),
          t('Das IAB, das Forschungsinstitut der Bundesagentur für Arbeit. Es prüft für rund 9.000 Tätigkeiten, ob ein Computer oder eine computergesteuerte Maschine sie vollständig übernehmen könnte.',
              'The IAB, the research institute of the Federal Employment Agency. It checks for about 9,000 tasks whether a computer or a computer-controlled machine could do them completely.'),
        ),
        (
          t('Stand', 'As of'),
          t('Technik von ${d.automationYear}, veröffentlicht 2024. Das ist die neueste Berechnung. Weil KI seitdem viel besser geworden ist, dürften die Werte heute höher liegen, vor allem bei Büro und IT.',
              'Technology of ${d.automationYear}, published in 2024. This is the latest calculation. As AI has become much better since then, the figures are probably higher today, above all in offices and IT.'),
        ),
        (
          t('Eigene Zuordnung', 'Our own matching'),
          t('Das IAB teilt Berufe anders ein als die Gruppen hier. Jeder Beruf hat den Wert des IAB-Bereichs bekommen, der am besten passt. Die Zahlen sind deshalb nur ungefähr. Bei „Handwerk und Facharbeit“ sind es 43\u00a0% bei Bauberufen und 75 bis 88\u00a0% bei Metall- und Elektroberufen. Rechtsberufe stuft das IAB höher ein als Soziales und Kultur.',
              'The IAB groups occupations differently. Each occupation got the figure of the IAB group that fits best, so the figures are only approximate. Within “Crafts and skilled trades” it is 43% for building and 75 to 88% for metal and electrical trades. The IAB rates law higher than social work and culture.'),
        ),
      ]),
      LinkButton(t('Bericht des IAB', 'Report by the IAB (German)'), 'https://doku.iab.de/kurzber/2024/kb2024-05.pdf'),
      Details(title: t('Wie die Berufe eingeteilt sind', 'How occupations are grouped'), [
        (
          t('Tätigkeit, nicht Branche', 'Occupation, not industry'),
          t('Wer in einem Autowerk die Buchhaltung macht, steht unter Büro. Zum Handwerk zählen auch gelernte technische Berufe in der Industrie, nicht nur Handwerksbetriebe.',
              'Someone who does the accounts in a car factory is counted under office. Crafts also include skilled technical trades in industry, not only craft businesses.'),
        ),
        (
          t('Grundlage', 'Basis'),
          t('Eine große Haushaltsbefragung (Eurostat), eingeteilt nach der internationalen Liste der Berufe ISCO-08. Die zwölf Gruppen sind eine eigene Zusammenfassung. Ein Vergleich mit früher fehlt, weil viele Berufe 2020 anders zugeordnet wurden.',
              'A large household survey (Eurostat), arranged by the international list of occupations ISCO-08. The twelve groups are our own summary. There is no comparison with earlier years, because many occupations were classified differently from 2020 on.'),
        ),
      ]),
    ];
  }

  // ---------------------------------------------------------------- the estimate

  List<Widget> _outlookView(Texts t) {
    final o = _data.outlook;
    String value(double v) => t.number(v / 1000, 1);
    String soon(String scenario) => value(o.at(scenario, o.soon));
    final next = '${int.parse(o.lastKnown) + 1}';
    return [
      Heading(t('Wie viele Beschäftigte gibt es in Zukunft?', 'How many people will be at work in future?')),
      const SizedBox(height: 4),
      Text(
        t('Eigene Schätzung in Millionen, je nach Zuwanderung (Zuzüge minus Fortzüge). Die Skala beginnt nicht bei null.', 'Our own estimate in millions, depending on immigration (people who come minus people who leave). The scale does not start at zero.'),
        style: mutedText,
      ),
      const SizedBox(height: 12),
      Panel(
        child: TrendChart(
          height: 280,
          events: ChartEvent.values,
          periods: o.years,
          lastKnown: o.lastKnown,
          projection: t('Schätzung', 'Estimate'),
          series: [
            ChartSeries(t('Bisher', 'So far'), Palette.muted, o.past),
            ChartSeries(t('Zuwanderung ${t.number(400000)} im Jahr', 'Immigration ${t.number(400000)} a year'), Palette.series[2], o.scenarios['high']!),
            ChartSeries(t('Zuwanderung ${t.number(250000)} im Jahr', 'Immigration ${t.number(250000)} a year'), Palette.series[0], o.scenarios['middle']!),
            ChartSeries(t('Ohne Zuwanderung', 'Without immigration'), Palette.series[1], o.scenarios['none']!),
          ],
          format: value,
          unit: 1000,
          axisFormat: (v, digits) => t.number(v / 1000, digits),
          periodName: (y) => y,
          label: t('Liniendiagramm: Beschäftigte seit 1991 und geschätzt bis 2050', 'Line chart: people at work since 1991 and estimated until 2050'),
        ),
      ),
      Explain(
        t('Die Zahl der Beschäftigten sinkt in allen drei Rechnungen. Von $next bis ${o.soon} werden ${_million(t, o.leaving)} Menschen 67 Jahre alt, aber nur ${_million(t, o.entering)} werden 20. ${o.lastKnown} gab es ${value(o.at('middle', o.lastKnown))} Millionen Beschäftigte. Ohne Zuwanderung wären es ${o.soon} noch ${soon('none')} Millionen, bei einer Zuwanderung von ${t.number(250000)} im Jahr ${soon('middle')} und bei ${t.number(400000)} im Jahr ${soon('high')} Millionen. ${o.migrationYear} kamen ${t.number((o.migration / 1000).round() * 1000)} Menschen mehr, als gingen.',
            'The number of people at work falls in all three calculations. From $next to ${o.soon}, ${_million(t, o.leaving)} people turn 67, but only ${_million(t, o.entering)} turn 20. In ${o.lastKnown} there were ${value(o.at('middle', o.lastKnown))} million people at work. Without immigration there would be ${soon('none')} million in ${o.soon}, with ${t.number(250000)} immigrants a year ${soon('middle')} million and with ${t.number(400000)} a year ${soon('high')} million. In ${o.migrationYear}, ${t.number((o.migration / 1000).round() * 1000)} more people came than left.'),
      ),
      Details(title: t('Wie geschätzt wurde', 'How the estimate was made'), [
        (
          t('Rechnung', 'Calculation'),
          t('Für jedes Alter von 15 bis 74 Jahren wird die künftige Bevölkerung (Eurostat, EUROPOP2025) mit dem Anteil multipliziert, der in diesem Alter heute arbeitet. Mit der Vorausberechnung des Statistischen Bundesamts kommt fast dasselbe heraus.',
              'For every age from 15 to 74, the future population (Eurostat, EUROPOP2025) is multiplied by the share of people of that age at work today. The projection of the Federal Statistical Office gives almost the same result.'),
        ),
        (
          t('Geburten und Sterbefälle', 'Births and deaths'),
          t('Sie sind eingerechnet. Geburten wirken aber erst spät: Wer heute geboren wird, kann erst Anfang der 2040er-Jahre zu den Beschäftigten zählen.',
              'They are included. But births take effect late: a child born today can only count as a person at work in the early 2040s.'),
        ),
        (
          t('Zuwanderung', 'Immigration'),
          t('Angenommen ist, dass Zugewanderte genauso oft arbeiten wie andere im gleichen Alter. In den ersten Jahren ist das meist seltener der Fall, dann wären es weniger Beschäftigte.',
              'The assumption is that immigrants work as often as others of the same age. In the first years this is usually less often the case, and then fewer people would be at work.'),
        ),
        (
          t('Länger arbeiten', 'Working longer'),
          t('Der Anteil der Beschäftigten unter den 60- bis 69-Jährigen ist in den letzten zehn Jahren deutlich gestiegen. Ginge das zehn Jahre lang halb so schnell weiter, gäbe es ${o.soon} rund ${t.number((o.later / 1e5).round() * 1e5)} Beschäftigte mehr.',
              'The share of people aged 60 to 69 at work has risen clearly in the last ten years. If this went on half as fast for ten years, there would be about ${t.number((o.later / 1e5).round() * 1e5)} more people at work in ${o.soon}.'),
        ),
        (
          t('Was fehlt', 'What is missing'),
          t('Wie viele Stellen es gibt, hängt auch von Wirtschaft und Technik ab. Die Schätzung zeigt nur, wie viele Menschen zum Arbeiten da wären.',
              'How many jobs there are also depends on the economy and technology. The estimate only shows how many people would be there to work.'),
        ),
      ]),
      LinkButton(t('Zum Vergleich: Studie des IAB (2021)', 'For comparison: study by the IAB (2021, German)'), 'https://doku.iab.de/kurzber/2021/kb2021-25.pdf'),
    ];
  }

  // ---------------------------------------------------------------- software development

  List<Widget> _softwareView(Texts t) {
    final s = widget.software;
    final (m, p) = (s.months, s.postings);
    final (own, all) = (s.ratio(), s.ratio(all: true));
    double at(String key, int back) => m.values[key]![m.periods.length - 1 - back]!;
    String year(String key) => t.change((at(key, 0) / at(key, 12) - 1) * 100);
    String posted(String key) => t.change(p.last(key) - 100);
    List<double> grown(String key) => [for (final v in p.values[key]!) v! - 100];
    final software = p.values['de_software']!;
    final top = p.periods[software.indexOf(software.nonNulls.reduce(math.max))];
    return [
      Heading(t('Softwareentwicklung', 'Software development')),
      const SizedBox(height: 4),
      Text(
        _ratio ? t('Wie viele Arbeitslose auf eine gemeldete Stelle kommen', 'Unemployed people for every registered vacancy') : t('Arbeitslose und offene Stellen, bei der Arbeitsagentur gemeldet', 'Unemployed people and vacancies, registered with the employment agency'),
        style: mutedText,
      ),
      _chips({false: t('Anzahl', 'Number'), true: t('Arbeitslose je Stelle', 'Unemployed per vacancy')}, _ratio, (v) => _ratio = v),
      Panel(
        child: TrendChart(
          fromZero: true,
          periods: m.periods,
          series: _ratio
              ? [ChartSeries(t('Softwareentwicklung', 'Software development'), Palette.series[0], own), ChartSeries(t('Alle Berufe', 'All occupations'), Palette.series[3], all)]
              : [ChartSeries(t('Arbeitslose', 'Unemployed'), Palette.series[1], m.values['unemployed']!), ChartSeries(t('Offene Stellen', 'Vacancies'), Palette.series[2], m.values['vacancies']!)],
          format: (v) => t.number(v, _ratio ? 1 : 0),
          axisFormat: t.number,
          periodName: t.monthName,
          label: t('Liniendiagramm: Arbeitslose und gemeldete Stellen in der Softwareentwicklung', 'Line chart: unemployed people and registered vacancies in software development'),
        ),
      ),
      Explain(
        _ratio
            ? t('In der Softwareentwicklung kommen auf eine gemeldete Stelle ${t.number(own.last, 1)} Arbeitslose, in allen Berufen zusammen ${t.number(all.last, 1)}. Im ${t.monthName(m.periods.first)} waren es ${t.number(own.first, 1)} und ${t.number(all.first, 1)}. Je höher die Linie, desto schwerer ist es, Arbeit zu finden.',
                'In software development there are ${t.number(own.last, 1)} unemployed people for every registered vacancy, in all occupations together ${t.number(all.last, 1)}. In ${t.monthName(m.periods.first)} it was ${t.number(own.first, 1)} and ${t.number(all.first, 1)}. The higher the line, the harder it is to find work.')
            : t('Im ${t.monthName(m.periods.last)} suchten ${t.number(m.last('unemployed'))} Arbeitslose eine Stelle in der Softwareentwicklung (${year('unemployed')} zum Vorjahr). Gemeldet waren ${t.number(m.last('vacancies'))} offene Stellen (${year('vacancies')}). Im ${t.monthName(m.periods.first)} waren es ${t.number(m.values['unemployed']!.first!)} Arbeitslose und ${t.number(m.values['vacancies']!.first!)} Stellen.',
                'In ${t.monthName(m.periods.last)}, ${t.number(m.last('unemployed'))} unemployed people were looking for a job in software development (${year('unemployed')} on the previous year). ${t.number(m.last('vacancies'))} vacancies were registered (${year('vacancies')}). In ${t.monthName(m.periods.first)} there were ${t.number(m.values['unemployed']!.first!)} unemployed people and ${t.number(m.values['vacancies']!.first!)} vacancies.'),
      ),
      Heading(t('Stellenanzeigen, hier und in den USA', 'Job postings, here and in the USA')),
      const SizedBox(height: 4),
      Text(t('Veränderung seit Februar 2020 in Prozent', 'Change since February 2020 in percent'), style: mutedText),
      const SizedBox(height: 12),
      Panel(
        child: TrendChart(
          fromZero: true,
          events: ChartEvent.values,
          periods: p.periods,
          series: [
            ChartSeries(t('Software, Deutschland', 'Software, Germany'), Palette.series[0], grown('de_software')),
            ChartSeries(t('Software, USA', 'Software, USA'), Palette.series[1], grown('us_software')),
            ChartSeries(t('Alle Berufe, Deutschland', 'All jobs, Germany'), Palette.series[2], grown('de_total')),
            ChartSeries(t('Alle Berufe, USA', 'All jobs, USA'), Palette.series[3], grown('us_total')),
          ],
          format: t.change,
          axisFormat: t.change,
          periodName: t.monthName,
          label: t('Liniendiagramm: Stellenanzeigen auf Indeed in Deutschland und den USA', 'Line chart: job postings on Indeed in Germany and the USA'),
        ),
      ),
      Explain(
        t('Anzeigen für Softwareentwicklung im ${t.monthName(p.periods.last)}, verglichen mit Februar 2020: in Deutschland ${posted('de_software')}, in den USA ${posted('us_software')}. Für alle Berufe zusammen: in Deutschland ${posted('de_total')}, in den USA ${posted('us_total')}. Am meisten Anzeigen für Softwareentwicklung gab es in Deutschland im ${t.monthName(top)}.',
            'Job postings for software development in ${t.monthName(p.periods.last)}, compared with February 2020: ${posted('de_software')} in Germany, ${posted('us_software')} in the USA. For all jobs together: ${posted('de_total')} in Germany, ${posted('us_total')} in the USA. In Germany, postings for software development were highest in ${t.monthName(top)}.'),
      ),
      Details([
        (
          t('Softwareentwicklung', 'Software development'),
          t('Berufsgruppe 434 der Bundesagentur für Arbeit. Andere IT-Berufe wie Administration gehören nicht dazu. Arbeitslose zählen nach dem Beruf, den sie suchen. Viele Stellen in der IT werden nicht gemeldet.',
              'Occupation group 434 of the Federal Employment Agency. Other IT jobs such as administration are not included. Unemployed people count by the job they are looking for. Many IT vacancies are not registered.'),
        ),
        (
          t('Stellenanzeigen', 'Job postings'),
          t('Anzeigen auf der Jobseite Indeed, um Jahreszeiten bereinigt. Sie zeigen, wie sich die Nachfrage verändert, nicht wie viele Stellen es gibt. Quelle: Indeed Hiring Lab, CC BY 4.0, Monatsmittel selbst berechnet.',
              'Postings on the job site Indeed, adjusted for the seasons. They show how demand changes, not how many jobs there are. Source: Indeed Hiring Lab, CC BY 4.0, monthly averages calculated by us.'),
        ),
        _eventNote(t),
      ]),
      const SizedBox(height: 14),
      ..._aiJobs(t),
      const SizedBox(height: 14),
      ..._aiLayoffs(t),
    ];
  }

  List<Widget> _aiJobs(Texts t) {
    final (m, day) = (widget.aiJobs.months, t.longDate(widget.aiJobs.day));
    String now(String key) => t.number(m.last(key));
    String first(String key) => t.number(m.values[key]!.first!);
    String share(String key) => t.percent(m.last(key) / m.last('${key}_all') * 100, 0);
    final begun = m.periods.length > 1;
    return [
      Heading(t('Offene Stellen bei OpenAI und Anthropic', 'Open jobs at OpenAI and Anthropic')),
      const SizedBox(height: 4),
      Text(t('Ausgeschriebene Stellen für Softwareentwicklung weltweit, ein Stand je Monat', 'Advertised jobs in software development worldwide, one count a month'), style: mutedText),
      const SizedBox(height: 12),
      Panel(
        child: TrendChart(
          fromZero: true,
          events: const [],
          periods: m.periods,
          series: [ChartSeries('OpenAI', Palette.series[0], m.values['openai']!), ChartSeries('Anthropic', Palette.series[1], m.values['anthropic']!)],
          format: t.number,
          axisFormat: t.number,
          periodName: t.monthName,
          label: t('Liniendiagramm: ausgeschriebene Stellen für Softwareentwicklung bei OpenAI und Anthropic', 'Line chart: advertised jobs in software development at OpenAI and Anthropic'),
        ),
      ),
      Explain(
        t('Am $day hatte OpenAI ${now('openai')} Stellen für Softwareentwicklung ausgeschrieben, Anthropic ${now('anthropic')}. Bei OpenAI sind das ${share('openai')} der ${now('openai_all')} Anzeigen insgesamt, bei Anthropic ${share('anthropic')} der ${now('anthropic_all')}. ${begun ? 'Im ${t.monthName(m.periods.first)} waren es ${first('openai')} und ${first('anthropic')}.' : 'Das ist die erste Zählung. Jeden Monat kommt eine dazu, erst dann ist eine Entwicklung zu sehen.'}',
            'On $day OpenAI advertised ${now('openai')} jobs in software development, Anthropic ${now('anthropic')}. That is ${share('openai')} of all ${now('openai_all')} postings at OpenAI and ${share('anthropic')} of all ${now('anthropic_all')} at Anthropic. ${begun ? 'In ${t.monthName(m.periods.first)} it was ${first('openai')} and ${first('anthropic')}.' : 'This is the first count. One is added every month, and only then will a trend be visible.'}'),
      ),
      Details([
        (
          t('Ausgeschriebene Stellen', 'Advertised jobs'),
          t('Anzeigen auf den Karriereseiten der beiden Unternehmen. Eine Anzeige kann für mehrere Stellen stehen, und dieselbe Stelle kann für mehrere Orte ausgeschrieben sein.',
              'Postings on the career pages of the two companies. One posting can stand for several jobs, and the same job can be advertised for several places.'),
        ),
        (
          t('Softwareentwicklung', 'Software development'),
          t('Eigene Zuordnung nach dem Titel der Anzeige: „Software Engineer“ in allen Varianten, dazu Full Stack, Frontend, Backend, Android, iOS, Daten und maschinelles Lernen. Nicht gezählt sind Forschung, IT-Sicherheit, Hardware, Kundenbetreuung und Teamleitung, auch wenn dort programmiert wird.',
              'Sorted by us by the title of the posting: “Software Engineer” in all variants, also full stack, frontend, backend, Android, iOS, data and machine learning. Research, IT security, hardware, customer support and team leads are not counted, even if they program.'),
        ),
        (
          t('Beginn der Reihe', 'Start of the series'),
          t('Januar 2027. Die Karriereseiten zeigen nur den heutigen Stand, Zahlen für frühere Monate liegen uns nicht vor.', 'January 2027. The career pages only show what is open today, and we have no figures for earlier months.'),
        ),
      ]),
    ];
  }

  List<Widget> _aiLayoffs(Texts t) {
    final (d, m) = (widget.aiLayoffs, widget.aiLayoffs.months);
    final (ai, last) = (m.values['ai']!, t.monthName(m.periods.last));
    final high = ai.nonNulls.reduce(math.max);
    final top = t.monthName(m.periods[ai.indexOf(high)]);
    final (sum, before) = (d.soFar('ai')!, d.soFar('ai', back: 1));
    final january = m.periods.last.endsWith('-01');
    final (span, spanEn) = january ? ('Im $last', 'In $last') : ('Von Januar bis $last', 'From January to $last');
    return [
      Heading(t('Entlassungen in den USA, die mit KI begründet werden', 'Layoffs in the USA that are attributed to AI')),
      const SizedBox(height: 4),
      Text(
        _layoffShare ? t('Anteil an allen angekündigten Entlassungen in Prozent', 'Share of all announced layoffs in percent') : t('Von Unternehmen angekündigt, je Monat', 'Announced by companies, per month'),
        style: mutedText,
      ),
      _chips({false: t('Entlassungen', 'Layoffs'), true: t('Anteil an allen', 'Share of all')}, _layoffShare, (v) => _layoffShare = v),
      Panel(
        child: TrendChart(
          columns: true,
          events: const [],
          periods: m.periods,
          series: [ChartSeries(t('Mit KI begründet', 'Attributed to AI'), Palette.series[3], _layoffShare ? d.shares : ai)],
          format: _layoffShare ? t.percent : t.number,
          axisFormat: _layoffShare ? t.percent : t.number,
          periodName: t.monthName,
          label: t('Säulendiagramm: in den USA angekündigte Entlassungen, die Unternehmen mit KI begründen', 'Column chart: layoffs announced in the USA that companies attribute to AI'),
        ),
      ),
      Explain(
        _layoffShare
            ? t('Im $last wurden ${t.percent(d.shares.last, 0)} der in den USA angekündigten Entlassungen mit KI begründet. $span waren es ${t.percent(sum / d.soFar('all')! * 100, 0)}. Die übrigen hatten andere Gründe, zum Beispiel die Wirtschaftslage oder Schließungen.',
                'In $last, ${t.percent(d.shares.last, 0)} of the layoffs announced in the USA were attributed to AI. $spanEn it was ${t.percent(sum / d.soFar('all')! * 100, 0)}. The others had different reasons, such as the economy or closures.')
            : t('Im $last haben Unternehmen in den USA ${t.number(ai.last!)} Entlassungen angekündigt und mit KI begründet, am meisten waren es im $top mit ${t.number(high)}. $span waren es zusammen ${t.number(sum)}${before == null ? '' : ', im gleichen Zeitraum ein Jahr zuvor ${t.number(before)}'}.',
                'In $last companies in the USA announced ${t.number(ai.last!)} layoffs and attributed them to AI, the most were ${t.number(high)} in $top. $spanEn it was ${t.number(sum)} in total${before == null ? '' : ', in the same period a year earlier ${t.number(before)}'}.'),
      ),
      Details([
        (
          t('Angekündigte Entlassungen', 'Announced layoffs'),
          t('In allen Branchen, nicht nur in der IT. Die Beratungsfirma Challenger, Gray & Christmas sammelt sie jeden Monat. Es sind Pläne, keine vollzogenen Kündigungen.',
              'In all industries, not only in IT. The consulting firm Challenger, Gray & Christmas collects them every month. They are plans, not dismissals that have taken place.'),
        ),
        (
          t('Mit KI begründet', 'Attributed to AI'),
          t('Das Unternehmen hat KI selbst als Grund genannt. Ob KI wirklich der Grund war, zeigt die Zahl nicht.', 'The company itself named AI as the reason. The figure does not show whether AI really was the reason.'),
        ),
        (
          t('Früher', 'Earlier'),
          t('Seit 2023 wird KI als eigener Grund gezählt. 2023 waren es ${t.number(4247)} Entlassungen, 2024 waren es ${t.number(12742)}. 2025 wurden weitere ${t.number(20219)} mit neuer Technik begründet, bei der KI nur möglicherweise eine Rolle spielt. Sie sind hier nicht enthalten.',
              'AI has been counted as a separate reason since 2023. In 2023 it was ${t.number(4247)} layoffs, in 2024 it was ${t.number(12742)}. In 2025 another ${t.number(20219)} were attributed to new technology in which AI only possibly plays a part. They are not included here.'),
        ),
        (t('Deutschland', 'Germany'), t('Eine solche Zählung ist uns für Deutschland nicht bekannt.', 'We know of no such count for Germany.')),
      ]),
      LinkButton('Challenger, Gray & Christmas', 'https://www.challengergray.com/blog/category/job-cuts-report/'),
    ];
  }

  // ---------------------------------------------------------------- artificial intelligence

  List<Widget> _aiView(Texts t) {
    final (tests, tasks, experts) = (widget.ai.tests, widget.ai.tasks, widget.ai.experts);
    String percent(double v) => t.percent(v, 0);
    (String, double) first(String key) {
      final i = tests.values[key]!.indexWhere((v) => v != null);
      return (t.monthName(tests.periods[i]), tests.values[key]![i]!);
    }

    double at(String period) => tasks.values['hours']![tasks.periods.indexOf(period)]!;
    final (scienceStart, science) = first('science');
    final (mathStart, math) = first('math');
    return [
      Heading(t('Wie schnell wird KI besser?', 'How fast does AI improve?')),
      const SizedBox(height: 4),
      Text(
        _tests
            ? t('Richtig gelöste Aufgaben, jeweils das beste KI-System bis zu diesem Monat', 'Tasks solved correctly, always the best AI system until that month')
            : t('Länge der Aufgaben, die das beste KI-System in der Hälfte der Fälle schafft, in Stunden', 'Length of the tasks the best AI system solves half of the time, in hours'),
        style: mutedText,
      ),
      _chips({true: t('Prüfungen', 'Exams'), false: t('Länge der Aufgaben', 'Length of tasks')}, _tests, (v) => _tests = v),
      Panel(
        child: TrendChart(
          fromZero: true,
          events: const [ChartEvent.chatgpt],
          periods: _tests ? tests.periods : tasks.periods,
          series: _tests
              ? [
                  ChartSeries(t('Wissenschaft', 'Science'), Palette.series[0], tests.values['science']!),
                  ChartSeries(t('Schwere Mathematik', 'Hard maths'), Palette.series[1], tests.values['math']!),
                  ChartSeries(t('Fachleute (Wissenschaft)', 'Experts (science)'), Palette.muted, [for (final _ in tests.periods) experts]),
                ]
              : [ChartSeries(t('Länge der Aufgaben', 'Length of tasks'), Palette.series[0], tasks.values['hours']!)],
          format: _tests ? percent : (v) => _span(t, v),
          axisFormat: _tests ? t.percent : t.number,
          periodName: t.monthName,
          label: t('Liniendiagramm: Leistung des jeweils besten KI-Systems', 'Line chart: performance of the best AI system at each time'),
        ),
      ),
      Explain(
        _tests
            ? t('Im $scienceStart löste das beste getestete System ${percent(science)} der Wissenschaftsfragen, im ${t.monthName(tests.periods.last)} waren es ${percent(tests.last('science'))}. Fachleute mit Doktortitel kamen auf ${percent(experts)}. Bei schweren Matheaufgaben stieg der Wert seit $mathStart von ${percent(math)} auf ${percent(tests.last('math'))}. Eine gute Prüfung heißt aber nicht, dass KI einen ganzen Beruf übernehmen kann.',
                'In $scienceStart the best tested system solved ${percent(science)} of the questions about science, in ${t.monthName(tests.periods.last)} it was ${percent(tests.last('science'))}. Experts with a doctorate reached ${percent(experts)}. For hard maths problems the figure rose from ${percent(math)} in $mathStart to ${percent(tests.last('math'))}. But a good exam does not mean that AI can take over a whole job.')
            : t('Gemessen wird, wie lange ein Mensch vom Fach für eine Aufgabe braucht. Als ChatGPT erschien, waren es rund ${t.number(at('2022-11') * 3600)} Sekunden, im ${t.monthName('2023-03')} schon ${t.number(at('2023-03') * 60)} Minuten und im ${t.monthName(tasks.periods.last)} rund ${t.number(tasks.last('hours'))} Stunden. Es geht vor allem um Programmieraufgaben. Werte über 16 Stunden sind unsicher.',
                'Measured is how long a skilled person needs for a task. When ChatGPT was released it was about ${t.number(at('2022-11') * 3600)} seconds, in ${t.monthName('2023-03')} already ${t.number(at('2023-03') * 60)} minutes and in ${t.monthName(tasks.periods.last)} about ${t.number(tasks.last('hours'))} hours. The tasks are mostly about programming. Values above 16 hours are uncertain.'),
      ),
      Details(title: t('Was genau gemessen wird', 'What exactly is measured'), [
        (
          t('Welche Systeme', 'Which systems'),
          t('Es zählt immer das beste Ergebnis aller bis dahin veröffentlichten Systeme, egal von welchem Hersteller. Getestet hat das Forschungsinstitut Epoch AI.',
              'The best result of all systems released until then counts, whoever made them. The tests were run by the research institute Epoch AI.'),
        ),
        (
          t('Wissenschaft', 'Science'),
          t('198 schwere Fragen aus Biologie, Chemie und Physik mit vier Antworten zur Auswahl (GPQA Diamond). Wer nur rät, kommt auf 25\u00a0%. Den Wert der Fachleute hat OpenAI gemessen. Die Fragen sind öffentlich, Systeme könnten einige aus dem Training kennen.',
              '198 hard questions from biology, chemistry and physics with four answers to choose from (GPQA Diamond). Guessing gives 25%. The figure for the experts was measured by OpenAI. The questions are public, so systems may know some from their training.'),
        ),
        (
          t('Schwere Mathematik', 'Hard maths'),
          t('Unveröffentlichte Aufgaben vom Studium bis zur Forschung (FrontierMath, Stufen 1 bis 3). OpenAI hat viele davon in Auftrag gegeben und kennt einen großen Teil.',
              'Unpublished problems from university level to research (FrontierMath, tiers 1 to 3). OpenAI commissioned many of them and knows a large part.'),
        ),
        (
          t('Länge der Aufgaben', 'Length of tasks'),
          t('Über hundert abgeschlossene Aufgaben mit klarem Ziel, vor allem Programmieren (METR). METR führt die Reihe seit September 2026 nicht weiter. Für die neuesten Systeme sind die Aufgaben zu kurz.',
              'More than a hundred self-contained tasks with a clear goal, mostly programming (METR). METR has not continued the series since September 2026. The tasks are too short for the latest systems.'),
        ),
        (
          t('Was das nicht zeigt', 'What this does not show'),
          t('Im Beruf fehlt oft eine klare Rückmeldung, ob etwas richtig ist. Bei solchen Aufgaben urteilten KI-Systeme im November 2026 noch schlechter als Fachleute (METR).',
              'At work there is often no clear feedback on whether something is right. On such tasks AI systems still judged worse than experts in November 2026 (METR).'),
        ),
      ]),
      LinkButton('Epoch AI (CC BY 4.0)', 'https://epoch.ai/benchmarks'),
      LinkButton('METR (CC BY 4.0)', 'https://metr.org/time-horizons/'),
      const SizedBox(height: 14),
      ..._artificialIntelligence(t),
    ];
  }
}

/// Hours as people say them: 36 seconds, 4 minutes, 2.0 hours.
String _span(Texts t, double hours) => hours < 1 / 60
    ? '${t.number(hours * 3600)} ${t('Sek.', 'sec')}'
    : hours < 1
    ? '${t.number(hours * 60)} ${t('Min.', 'min')}'
    : '${t.number(hours, 1)} ${t('Std.', 'h')}';

/// What the dashed lines in the charts mean.
(String, String) _eventNote(Texts t) => (t('Gestrichelte Linien', 'Dashed lines'), eventText(t));

/// One group of occupations: name, number, bar and examples.
class _JobBar extends StatelessWidget {
  const _JobBar({required this.name, required this.examples, required this.value, required this.share, required this.part, required this.color, required this.automatable});

  final String name, examples, value, share;
  final double part, automatable;
  final Color color;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: 10,
              children: [
                Text(name, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, height: 1.3)),
                Text.rich(
                  TextSpan(children: [TextSpan(text: value, style: const TextStyle(fontWeight: FontWeight.w700)), TextSpan(text: '  $share', style: const TextStyle(color: Palette.muted))]),
                  style: const TextStyle(fontSize: 14, fontFeatures: [FontFeature.tabularFigures()]),
                ),
              ],
            ),
          ),
          const SizedBox(height: 5),
          FractionallySizedBox(
            widthFactor: part.clamp(0.01, 1),
            child: Container(height: 9, decoration: BoxDecoration(color: color, borderRadius: const BorderRadius.horizontal(right: Radius.circular(4)))),
          ),
          const SizedBox(height: 3),
          Text(examples, style: mutedText.copyWith(fontSize: 12.5)),
          const SizedBox(height: 5),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: '${Texts.of(context)('Automatisierbar', 'Automatable')}  ', style: const TextStyle(color: Palette.muted)),
                TextSpan(text: '${Texts.of(context)('etwa', 'about')} ${Texts.of(context).percent(automatable, 0)}', style: const TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
            style: const TextStyle(fontSize: 12.5),
          ),
          const SizedBox(height: 4),
          // A filled part of a visible track, unlike the bar above, which shows a number of people
          ExcludeSemantics(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(value: automatable / 100, minHeight: 5, color: const Color(0xFFBFC3CC), backgroundColor: const Color(0x2EFFFFFF)),
            ),
          ),
        ],
      ),
    ),
  );
}

/// There is no figure for Germany, so the page says that first and then what is known instead.
List<Widget> _artificialIntelligence(Texts t) => [
  Heading(t('Wie viele Jobs hat KI schon ersetzt?', 'How many jobs has AI already replaced?')),
  const SizedBox(height: 8),
  Explain(
    t('Eine verlässliche Zahl für Deutschland gibt es nicht. Die Statistik zählt, wie viele Menschen arbeitslos sind, aber nicht, ob KI der Grund ist. Daten bis Ende 2025 zeigen keinen allgemeinen Einbruch in Berufen mit viel KI. Bei jungen Beschäftigten gibt es in einigen Bereichen aber erste Warnzeichen.',
        'There is no reliable figure for Germany. The statistics count how many people are unemployed, but not whether AI is the reason. Data up to the end of 2025 show no general slump in occupations with a lot of AI. For young employees, however, there are first warning signs in some areas.'),
  ),
  Points([
    (
      t('Gemessen', 'Measured'),
      t('In Berufen, in denen KI viele Aufgaben übernehmen kann, gab es 2025 rund 1\u00a0% mehr Vollzeitbeschäftigte als 2022. In den übrigen Berufen waren es gut 3\u00a0% weniger. (IAB, Oktober 2026)',
          'In occupations where AI can take over many tasks, there were about 1% more full-time employees in 2025 than in 2022. In the other occupations there were a good 3% fewer. (IAB, October 2026)'),
    ),
    (
      t('Junge Beschäftigte', 'Young employees'),
      t('Bei den 20- bis 29-Jährigen ist es umgekehrt: 3,8\u00a0% weniger in Berufen mit viel KI, 2,6\u00a0% weniger in den übrigen. Das IAB hält die schwache Wirtschaft für den wichtigeren Grund. In der Industrie und in Berufen ohne Studium sieht es ein mögliches Warnsignal.',
          'Among people aged 20 to 29 it is the other way round: 3.8% fewer in occupations with a lot of AI, 2.6% fewer in the others. The IAB considers the weak economy the more important reason. In manufacturing and in occupations without a degree it sees a possible warning sign.'),
    ),
    (
      t('Erwartet', 'Expected'),
      t('27\u00a0% der Unternehmen rechneten 2025 damit, dass KI in den nächsten fünf Jahren Stellen kostet. 5\u00a0% rechneten mit zusätzlichen Stellen, zwei Drittel mit keiner Änderung. (ifo, Juni 2025)',
          'In 2025, 27% of companies expected AI to cost jobs within the next five years. 5% expected additional jobs, two thirds no change. (ifo, June 2025)'),
    ),
    (
      t('Angekündigt in den USA', 'Announced in the USA'),
      t('Dort zählt eine Beratungsfirma, welche Gründe Unternehmen selbst für Entlassungen nennen. Von Januar bis November 2026 war es bei 142.393 geplanten Entlassungen KI, das sind 21\u00a0% aller angekündigten Entlassungen. Ein Jahr zuvor waren es 54.694. (Challenger, November 2026)',
          'There a consulting firm counts the reasons companies themselves give for layoffs. From January to November 2026 it was AI for 142,393 planned layoffs, 21% of all announced layoffs. A year earlier it was 54,694. (Challenger, November 2026)'),
    ),
    (
      t('Auf lange Sicht', 'In the long run'),
      t('In einem Szenario des IAB gibt es in 15 Jahren etwa gleich viele Arbeitsplätze wie ohne mehr KI. Rund 1,6 Millionen Stellen entstehen dabei neu oder fallen weg. (IAB, 2025)',
          'In a scenario of the IAB there are about as many jobs in 15 years as without more AI. About 1.6 million jobs are created or lost along the way. (IAB, 2025)'),
    ),
  ]),
  Details(title: t('Warum es keine genaue Zahl gibt', 'Why there is no exact figure'), [
    (
      t('Schwer zu trennen', 'Hard to separate'),
      t('Oft kommt vieles zusammen: schwache Wirtschaft, weniger Aufträge, neue Technik. Manche Stelle wird auch nur nicht neu besetzt. Die Bundesregierung schrieb im August 2026, KI führe bislang nicht zu einem systematischen Abbau von Beschäftigung. Die Folgen seien aber schwer von anderen Ursachen zu trennen.',
          'Often many things come together: a weak economy, fewer orders, new technology. Some jobs are simply not filled again. The federal government wrote in August 2026 that AI has not led to a systematic loss of employment so far, but that its effects are hard to separate from other causes.'),
    ),
    (
      t('Was das IAB misst', 'What the IAB measures'),
      t('Wie viele Aufgaben eines Berufs KI übernehmen könnte, nicht ob ein Betrieb sie wirklich einsetzt. Die Zahlen zeigen einen Zusammenhang, keinen Beweis. Das IAB ist das Forschungsinstitut der Bundesagentur für Arbeit.',
          'How many tasks of an occupation AI could take over, not whether a company really uses it. The figures show a connection, not proof. The IAB is the research institute of the Federal Employment Agency.'),
    ),
    (
      t('Wie verbreitet KI ist', 'How common AI is'),
      t('2026 nutzten 37\u00a0% der Unternehmen ab 10 Beschäftigten KI, 2025 waren es 26\u00a0%. Quelle: Statistisches Bundesamt.', 'In 2026, 37% of companies with at least 10 employees used AI, in 2025 it was 26%. Source: Federal Statistical Office.'),
    ),
  ]),
  LinkButton(t('Studie des IAB', 'Study by the IAB (German)'), 'https://www.iab-forum.de/ki-als-jobkiller-fuer-berufseinsteiger-entwarnung-mit-vorbehalt'),
  LinkButton(t('Umfrage des ifo Instituts', 'Survey by the ifo Institute (German)'), 'https://www.ifo.de/pressemitteilung/2025-06-05/ein-viertel-der-unternehmen-rechnet-mit-stellenabbau-durch-kuenstliche'),
  LinkButton(t('Bericht von Challenger (Englisch)', 'Report by Challenger'), 'https://www.challengergray.com/wp-content/uploads/2026/12/Challenger-Report-November-2026.pdf'),
  LinkButton(t('Antwort der Bundesregierung', 'Answer of the federal government (German)'), 'https://dserver.bundestag.de/btd/21/076/2107620.pdf'),
];
