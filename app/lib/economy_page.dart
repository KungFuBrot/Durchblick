/// The economy: ten figures at a glance, each with a page behind it.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'budget_page.dart';
import 'charts.dart';
import 'company_page.dart';
import 'data.dart';
import 'debt_page.dart';
import 'income_page.dart';
import 'pension_page.dart';
import 'tax_page.dart';
import 'texts.dart';
import 'ui.dart';
import 'wealth_page.dart';

List<double?> _tail(List<double?> values, int count) => values.length <= count ? values : values.sublist(values.length - count);

class EconomyPage extends StatelessWidget {
  const EconomyPage({super.key, required this.data});

  final AppData data;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    final e = data.economy;
    final labour = e.labour;
    final germany = data.debt.byCode('DEU');
    final budget = data.budget;
    final burden = data.burden.total;
    void open(Widget page) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
    return ListView(
      key: const PageStorageKey('economy'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      children: [
        _Figure(
          title: t('Wirtschaftswachstum', 'Economic growth'),
          value: t.signedPercent(e.growth.last('value')),
          note: t('${t.quarterName(e.growth.periods.last)}, zum Vorquartal', '${t.quarterName(e.growth.periods.last)}, on the previous quarter'),
          chart: Sparkline(_tail(e.growth.values['value']!, 12), Palette.series[0], columns: true),
          onTap: () => open(_GrowthPage(e)),
        ),
        _Figure(
          title: t('Inflation', 'Inflation'),
          value: t.percent(e.inflation.last('value')),
          note: t('${t.monthName(e.inflation.periods.last)}, zum Vorjahr', '${t.monthName(e.inflation.periods.last)}, on the previous year'),
          chart: Sparkline(_tail(e.inflation.values['value']!, 48), Palette.series[3]),
          onTap: () => open(_InflationPage(e.inflation)),
        ),
        _Figure(
          title: t('Löhne und Renten', 'Wages and pensions'),
          value: t.signedPercent(e.realWages),
          note: t('Löhne nach Abzug der Inflation, zum Vorjahr', 'wages after inflation, on the previous year'),
          chart: Sparkline(data.generations.wage, Palette.series[0]),
          onTap: () => open(IncomePage(data.generations)),
        ),
        _Figure(
          title: t('Unternehmen', 'Companies'),
          value: t.euroBillions(data.companies.dividends.last),
          note: t('Dividenden der DAX-Konzerne, ${data.companies.dividendYears.last}', 'dividends of the DAX companies, ${data.companies.dividendYears.last}'),
          chart: Sparkline(data.companies.dividends, Palette.series[1], columns: true),
          onTap: () => open(CompanyPage(data.companies)),
        ),
        _Figure(
          title: t('Arm und Reich', 'Rich and poor'),
          value: t.percent(data.inequality.wealth.top.last, 0),
          note: t('des Vermögens gehören dem reichsten 1\u00a0%, ${data.inequality.wealth.years.last}', 'of wealth belongs to the richest 1%, ${data.inequality.wealth.years.last}'),
          chart: Sparkline(data.inequality.wealth.top, Palette.series[1]),
          onTap: () => open(WealthPage(data.inequality, data.profits)),
        ),
        _Figure(
          title: t('Rente und Generationen', 'Pensions and generations'),
          value: t.number(data.generations.people(data.generations.ages[65]!.old, data.generations.lastKnown)),
          note: t('Ältere ab 65 je 100 Menschen im Erwerbsalter, ${data.generations.lastKnown}', 'people aged 65 and over per 100 of working age, ${data.generations.lastKnown}'),
          chart: Sparkline(data.generations.ages[65]!.old, Palette.series[1]),
          onTap: () => open(PensionPage(data.generations)),
        ),
        _Figure(
          title: t('Arbeitsmarkt', 'Labour market'),
          value: t.number(labour.last('unemployed') / labour.last('vacancies'), 1),
          note: t('Arbeitslose je offene Stelle, ${t.monthName(labour.periods.last)}', 'unemployed per vacancy, ${t.monthName(labour.periods.last)}'),
          chart: Sparkline([
            for (var i = 0; i < labour.periods.length; i++) labour.values['unemployed']![i]! / labour.values['vacancies']![i]!,
          ], Palette.series[2]),
          onTap: () => open(_LabourPage(e)),
        ),
        _Figure(
          title: t('Staatshaushalt', 'State budget'),
          value: t.euroBillions(budget.spendingTotal.last),
          note: t('Ausgaben ${budget.years.last}, Einnahmen ${t.euroBillions(budget.revenueTotal.last)}', 'spending in ${budget.years.last}, revenue ${t.euroBillions(budget.revenueTotal.last)}'),
          chart: Sparkline(BudgetMetric.real.all(budget, budget.spendingTotal), Palette.series[1]),
          onTap: () => open(BudgetPage(budget)),
        ),
        _Figure(
          title: t('Wer zahlt welche Steuern?', 'Who pays which taxes?'),
          value: t('${t.number(burden.reduce(math.min))} bis ${t.percent(burden.reduce(math.max), 0)}', '${t.number(burden.reduce(math.min))} to ${t.percent(burden.reduce(math.max), 0)}'),
          note: t('des Einkommens gehen an Staat und Sozialkassen, je nach Einkommen (${data.burden.year})', 'of income goes to the state and social insurance, depending on income (${data.burden.year})'),
          chart: Sparkline(burden, Palette.series[4]),
          onTap: () => open(TaxPage(data.burden)),
        ),
        _Figure(
          title: t('Staatsschulden', 'Government debt'),
          value: t.percent(germany.ratio.last!),
          note: t('der Wirtschaftsleistung, ${data.debt.years.last}', 'of GDP, ${data.debt.years.last}'),
          chart: Sparkline(germany.ratio, Palette.series[1]),
          onTap: () => open(DebtPage(data.debt)),
        ),
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.title, required this.value, required this.note, required this.chart, required this.onTap});

  final String title, value, note;
  final Widget chart;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Panel(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 13, 10, 13),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                Text(value, style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800, letterSpacing: -0.6, height: 1.25)),
                Text(note, style: mutedText.copyWith(fontSize: 12.5)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(flex: 2, child: SizedBox(height: 54, child: chart)),
          const Icon(Icons.chevron_right, color: Palette.muted),
        ],
      ),
    ),
  );
}

/// A page with one chart and what is behind it.
class ChartPage extends StatelessWidget {
  const ChartPage({super.key, required this.title, required this.subtitle, required this.chart, required this.text, this.details = const [], this.links = const []});

  final String title, subtitle;
  final Widget chart;
  final String text;
  final List<(String, String)> details;
  final List<Widget> links;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        Text(subtitle, style: mutedText),
        const SizedBox(height: 14),
        Panel(child: chart),
        Explain(text),
        if (details.isNotEmpty) Details(details),
        ...links,
      ],
    ),
  );
}

class _GrowthPage extends StatelessWidget {
  const _GrowthPage(this.economy);

  final Economy economy;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    final (growth, years) = (economy.growth, economy.gdpYears);
    return ChartPage(
      title: t('Wirtschaftswachstum', 'Economic growth'),
      text: t(
        'Über null wächst die Wirtschaft, darunter schrumpft sie. Von 2015 bis ${years.periods.last} ist die Wirtschaft preisbereinigt um ${t.percent(years.last('total') - 100)} gewachsen, je Einwohner um ${t.percent(years.last('person') - 100)}.',
        'Above zero the economy grows, below it shrinks. From 2015 to ${years.periods.last} the economy grew by ${t.percent(years.last('total') - 100)} after inflation, and by ${t.percent(years.last('person') - 100)} per person.',
      ),
      subtitle: t('Veränderung zum Vorquartal', 'Change on the previous quarter'),
      chart: TrendChart(
        columns: true,
        periods: growth.periods,
        series: [ChartSeries(t('zum Vorquartal', 'on previous quarter'), Palette.series[0], growth.values['value']!)],
        format: t.signedPercent,
        axisFormat: t.percent,
        periodName: t.quarterName,
        label: t('Säulendiagramm: Wirtschaftswachstum je Quartal', 'Column chart: economic growth per quarter'),
      ),
      details: [
        (
          t('Bruttoinlandsprodukt', 'Gross domestic product'),
          t('Der Wert aller Waren und Dienste, die in Deutschland entstehen, bereinigt um Preise, Jahreszeiten und Arbeitstage. Quelle: Eurostat.',
              'The value of all goods and services produced in Germany, adjusted for prices, seasons and working days. Source: Eurostat.'),
        ),
      ],
    );
  }
}

class _InflationPage extends StatelessWidget {
  const _InflationPage(this.inflation);

  final Series inflation;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    return ChartPage(
      title: t('Inflation', 'Inflation'),
      subtitle: t('Anstieg der Preise im Vergleich zum Vorjahr', 'Rise in prices compared with the previous year'),
      chart: TrendChart(
        fromZero: true,
        periods: inflation.periods,
        series: [ChartSeries(t('Inflation', 'Inflation'), Palette.series[3], inflation.values['value']!)],
        format: t.percent,
        axisFormat: t.percent,
        periodName: t.monthName,
        label: t('Liniendiagramm: Inflation je Monat', 'Line chart: inflation per month'),
      ),
      text: t(
        'Bei ${t.percent(inflation.last('value'))} kostet ein Einkauf, der vor einem Jahr 100 € kostete, im Schnitt ${t.number(100 + inflation.last('value'), 2)} €. Fällt die Linie, steigen die Preise langsamer. Billiger wird es erst unter null.',
        'At ${t.percent(inflation.last('value'))}, shopping that cost €100 a year ago costs €${t.number(100 + inflation.last('value'), 2)} on average. When the line falls, prices rise more slowly. Things only get cheaper below zero.',
      ),
      details: [
        (
          t('Verbraucherpreise', 'Consumer prices'),
          t('Harmonisierter Verbraucherpreisindex, der in der ganzen EU gleich berechnet wird. Er weicht leicht vom Wert des Statistischen Bundesamts ab. Quelle: Eurostat.',
              'Harmonised index of consumer prices, calculated the same way across the EU. It differs slightly from the figure of the German statistics office. Source: Eurostat.'),
        ),
      ],
    );
  }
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

class _LabourPage extends StatelessWidget {
  const _LabourPage(this.economy);

  final Economy economy;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    final (labour, all) = (economy.labour, economy.allVacancies);
    return ChartPage(
      title: t('Arbeitsmarkt', 'Labour market'),
      subtitle: t('Arbeitslose und gemeldete offene Stellen, in Millionen', 'Unemployed people and registered vacancies, in millions'),
      chart: TrendChart(
        fromZero: true,
        periods: labour.periods,
        series: [
          ChartSeries(t('Arbeitslose', 'Unemployed'), Palette.series[1], labour.values['unemployed']!),
          ChartSeries(t('offene Stellen', 'Vacancies'), Palette.series[2], labour.values['vacancies']!),
        ],
        format: (v) => t.number(v / 1e6, 2),
        unit: 1e6,
        axisFormat: (v, digits) => t.number(v / 1e6, digits),
        periodName: t.monthName,
        label: t('Liniendiagramm: Arbeitslose und offene Stellen in Millionen', 'Line chart: unemployed people and vacancies in millions'),
      ),
      text: t(
        'Je weiter die Linien auseinanderliegen, desto schwerer ist es, Arbeit zu finden. Zurzeit kommen auf eine gemeldete Stelle ${t.number(labour.last('unemployed') / labour.last('vacancies'), 1)} Arbeitslose.',
        'The further apart the lines are, the harder it is to find work. At the moment there are ${t.number(labour.last('unemployed') / labour.last('vacancies'), 1)} unemployed people for every registered vacancy.',
      ),
      details: [
        (
          t('Offene Stellen', 'Vacancies'),
          t('Gezählt sind Stellen, die Arbeitgeber der Bundesagentur für Arbeit melden. Nach einer Befragung der Betriebe waren es im ${t.quarterName(all.periods.last)} insgesamt rund ${t.number(all.last('value') / 1e6, 1)} Millionen.',
              'Only vacancies that employers report to the Federal Employment Agency are counted. According to a survey of companies there were about ${t.number(all.last('value') / 1e6, 1)} million in total in ${t.quarterName(all.periods.last)}.'),
        ),
      ],
      links: [
        LinkButton(t('Mehr zum Arbeitsmarkt', 'More on the labour market (German)'), 'https://kungfubrot.github.io/Jobmarkt/'),
        const SizedBox(height: 14),
        ..._artificialIntelligence(t),
      ],
    );
  }
}
