/// The economy: five figures at a glance, each with a page behind it.
library;

import 'package:material_ui/material_ui.dart';

import 'charts.dart';
import 'data.dart';
import 'debt_page.dart';
import 'texts.dart';
import 'ui.dart';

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
          onTap: () => open(_GrowthPage(e.growth)),
        ),
        _Figure(
          title: t('Inflation', 'Inflation'),
          value: t.percent(e.inflation.last('value')),
          note: t('${t.monthName(e.inflation.periods.last)}, zum Vorjahr', '${t.monthName(e.inflation.periods.last)}, on the previous year'),
          chart: Sparkline(_tail(e.inflation.values['value']!, 48), Palette.series[3]),
          onTap: () => open(_InflationPage(e.inflation)),
        ),
        _Figure(
          title: t('Löhne, Renten, Gewinne', 'Wages, pensions, profits'),
          value: t.signedPercent(e.realWages),
          note: t('Löhne nach Abzug der Inflation, zum Vorjahr', 'wages after inflation, on the previous year'),
          chart: Sparkline(_tail(e.income.values['wages']!, 40), Palette.series[0]),
          onTap: () => open(_IncomePage(e.income)),
        ),
        _Figure(
          title: t('Staatsschulden', 'Government debt'),
          value: t.percent(germany.ratio.last!),
          note: t('der Wirtschaftsleistung, ${data.debt.years.last}', 'of GDP, ${data.debt.years.last}'),
          chart: Sparkline(germany.ratio, Palette.series[1]),
          onTap: () => open(DebtPage(data.debt)),
        ),
        _Figure(
          title: t('Arbeitsmarkt', 'Labour market'),
          value: t.number(labour.last('unemployed') / labour.last('vacancies'), 1),
          note: t('Arbeitslose je offene Stelle, ${t.monthName(labour.periods.last)}', 'unemployed per vacancy, ${t.monthName(labour.periods.last)}'),
          chart: Sparkline([
            for (var i = 0; i < labour.periods.length; i++) labour.values['unemployed']![i]! / labour.values['vacancies']![i]!,
          ], Palette.series[2]),
          onTap: () => open(_LabourPage(labour)),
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
  const ChartPage({super.key, required this.title, required this.subtitle, required this.chart, this.text, this.details = const [], this.links = const []});

  final String title, subtitle;
  final Widget chart;
  final String? text;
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
        if (text != null) Padding(padding: const EdgeInsets.only(top: 6, bottom: 8), child: Text(text!, style: const TextStyle(fontSize: 15.5, height: 1.5))),
        if (details.isNotEmpty) Details(details),
        ...links,
      ],
    ),
  );
}

class _GrowthPage extends StatelessWidget {
  const _GrowthPage(this.growth);

  final Series growth;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    return ChartPage(
      title: t('Wirtschaftswachstum', 'Economic growth'),
      subtitle: t('Veränderung zum Vorquartal', 'Change on the previous quarter'),
      chart: TrendChart(
        columns: true,
        periods: growth.periods,
        series: [ChartSeries(t('zum Vorquartal', 'on previous quarter'), Palette.series[0], growth.values['value']!)],
        format: t.signedPercent,
        axisFormat: (v) => t.percent(v, 0),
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
        axisFormat: (v) => t.percent(v, v % 1 == 0 ? 0 : 1),
        periodName: t.monthName,
        label: t('Liniendiagramm: Inflation je Monat', 'Line chart: inflation per month'),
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

class _IncomePage extends StatelessWidget {
  const _IncomePage(this.income);

  final Series income;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    String since(String key) => t.percent(income.last(key) - 100, 0);
    return ChartPage(
      title: t('Löhne, Renten, Gewinne', 'Wages, pensions, profits'),
      subtitle: t('Entwicklung seit 2015, Jahr 2015 = 100', 'Development since 2015, year 2015 = 100'),
      chart: TrendChart(
        periods: income.periods,
        series: [
          ChartSeries(t('Löhne', 'Wages'), Palette.series[0], income.values['wages']!),
          ChartSeries(t('Gewinne', 'Profits'), Palette.series[1], income.values['profits']!),
          ChartSeries(t('Renten', 'Pensions'), Palette.series[2], income.values['pensions']!),
          ChartSeries(t('Preise', 'Prices'), Palette.series[3], income.values['prices']!),
        ],
        format: (v) => t.number(v, 1),
        axisFormat: t.number,
        periodName: (p) => t('Vier Quartale bis ${t.quarterName(p)}', 'Four quarters to ${t.quarterName(p)}'),
        label: t('Liniendiagramm: Löhne, Gewinne, Renten und Preise, 2015 gleich 100', 'Line chart: wages, profits, pensions and prices, 2015 equals 100'),
      ),
      text: t(
        'Seit 2015 stiegen die Löhne um ${since('wages')}, die Gewinne um ${since('profits')} und die Renten um ${since('pensions')}. Die Preise stiegen um ${since('prices')}.',
        'Since 2015 wages have risen by ${since('wages')}, profits by ${since('profits')} and pensions by ${since('pensions')}. Prices have risen by ${since('prices')}.',
      ),
      details: [
        (t('Löhne', 'Wages'), t('Bruttolöhne und -gehälter je Arbeitnehmer, einschließlich Teilzeit und Sonderzahlungen.', 'Gross wages and salaries per employee, including part-time work and bonuses.')),
        (
          t('Renten', 'Pensions'),
          t('Aktueller Rentenwert, also der Wert eines Rentenpunkts (bis 2022 West). Er zeigt die jährliche Rentenanpassung, nicht die Höhe einzelner Renten.',
              'The current pension value, that is the value of one pension point (until 2022 for western Germany). It shows the yearly adjustment, not the size of individual pensions.'),
        ),
        (
          t('Gewinne', 'Profits'),
          t('Betriebsüberschuss aller Unternehmen und Einkommen der Selbstständigen, vor Abschreibungen und Steuern. Gewinne einzelner Konzerne können stark abweichen.',
              'Operating surplus of all companies and income of the self-employed, before depreciation and taxes. Profits of single corporations can differ a lot.'),
        ),
        (t('Preise', 'Prices'), t('Liegt eine Linie über den Preisen, ist die Kaufkraft gestiegen.', 'Where a line is above prices, purchasing power has risen.')),
        (t('Quellen', 'Sources'), t('Eurostat und Rentenwertbestimmungsverordnungen, eigene Berechnung.', 'Eurostat and the German pension value ordinances, own calculation.')),
      ],
    );
  }
}

class _LabourPage extends StatelessWidget {
  const _LabourPage(this.labour);

  final Series labour;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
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
        axisFormat: (v) => t.number(v / 1e6, 1),
        periodName: t.monthName,
        label: t('Liniendiagramm: Arbeitslose und offene Stellen in Millionen', 'Line chart: unemployed people and vacancies in millions'),
      ),
      details: [
        (
          t('Offene Stellen', 'Vacancies'),
          t('Gezählt sind Stellen, die Arbeitgeber der Bundesagentur für Arbeit melden. Tatsächlich gibt es mehr.',
              'Only vacancies that employers report to the Federal Employment Agency are counted. In fact there are more.'),
        ),
      ],
      links: [LinkButton(t('Mehr zum Arbeitsmarkt', 'More on the labour market (German)'), 'https://kungfubrot.github.io/Jobmarkt/')],
    );
  }
}
