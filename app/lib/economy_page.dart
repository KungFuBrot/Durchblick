/// The economy: seven figures at a glance, each with a page behind it.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'budget_page.dart';
import 'charts.dart';
import 'data.dart';
import 'debt_page.dart';
import 'tax_page.dart';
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
          title: t('Löhne, Renten, Gewinne', 'Wages, pensions, profits'),
          value: t.signedPercent(e.realWages),
          note: t('Löhne nach Abzug der Inflation, zum Vorjahr', 'wages after inflation, on the previous year'),
          chart: Sparkline(e.realIncome('wages'), Palette.series[0]),
          onTap: () => open(_IncomePage(e, data.profits)),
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
  const _GrowthPage(this.economy);

  final Economy economy;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    final (growth, years) = (economy.growth, economy.gdpYears);
    return ChartPage(
      title: t('Wirtschaftswachstum', 'Economic growth'),
      text: t(
        'Von 2015 bis ${years.periods.last} ist die Wirtschaft preisbereinigt um ${t.percent(years.last('total') - 100)} gewachsen, je Einwohner um ${t.percent(years.last('person') - 100)}.',
        'From 2015 to ${years.periods.last} the economy grew by ${t.percent(years.last('total') - 100)} after inflation, and by ${t.percent(years.last('person') - 100)} per person.',
      ),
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

enum _IncomeView { real, nominal, sizes }

class _IncomePage extends StatefulWidget {
  const _IncomePage(this.economy, this.profits);

  final Economy economy;
  final SizeProfits profits;

  @override
  State<_IncomePage> createState() => _IncomePageState();
}

class _IncomePageState extends State<_IncomePage> {
  _IncomeView _view = _IncomeView.real;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t('Löhne, Renten, Gewinne', 'Wages, pensions, profits'))),
      body: ListView(
        key: PageStorageKey('income${_view.name}'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          Choice<_IncomeView>(
            selected: _view,
            options: {
              _IncomeView.real: t('Kaufkraft', 'After inflation'),
              _IncomeView.nominal: t('Mit Inflation', 'In euros'),
              _IncomeView.sizes: t('Klein und groß', 'Small and large'),
            },
            onChanged: (v) => setState(() => _view = v),
          ),
          const SizedBox(height: 12),
          ..._view == _IncomeView.sizes ? _sizes(t) : _development(t, real: _view == _IncomeView.real),
        ],
      ),
    );
  }

  List<Widget> _development(Texts t, {required bool real}) {
    final years = widget.economy.incomeYears;
    List<double?> line(String key) => real ? widget.economy.realIncome(key) : years.values[key]!;
    String change(String key) => t.signedPercent(line(key).last! - 100, 0);
    return [
      Text(
        real
            ? t('Jahr 2015 = 100, nach Abzug der Inflation. So viel kann man sich davon leisten.', 'Year 2015 = 100, after inflation. This is what the money can buy.')
            : t('Jahr 2015 = 100, ohne Rücksicht auf die Preise', 'Year 2015 = 100, regardless of prices'),
        style: mutedText,
      ),
      const SizedBox(height: 12),
      Panel(
        child: TrendChart(
          periods: years.periods,
          series: [
            ChartSeries(t('Löhne', 'Wages'), Palette.series[0], line('wages')),
            ChartSeries(t('Gewinne', 'Profits'), Palette.series[1], line('profits')),
            ChartSeries(t('Renten', 'Pensions'), Palette.series[2], line('pensions')),
            if (!real) ChartSeries(t('Preise', 'Prices'), Palette.series[3], line('prices')),
          ],
          format: (v) => t.number(v, 1),
          axisFormat: t.number,
          periodName: (p) => p,
          label: t('Liniendiagramm: Löhne, Gewinne und Renten, 2015 gleich 100', 'Line chart: wages, profits and pensions, 2015 equals 100'),
        ),
      ),
      _Reading(
        t('Von 2015 bis ${years.periods.last}: Löhne ${change('wages')}, Renten ${change('pensions')}, Gewinne ${change('profits')}', 'From 2015 to ${years.periods.last}: wages ${change('wages')}, pensions ${change('pensions')}, profits ${change('profits')}') +
            (real
                ? t(', jeweils nach Abzug der Inflation. Gewinne schwanken von Jahr zu Jahr stark.', ', each after inflation. Profits vary a lot from year to year.')
                : t('. Die Preise stiegen um ${t.percent(line('prices').last! - 100, 0)}.', '. Prices rose by ${t.percent(line('prices').last! - 100, 0)}.')),
      ),
      Details([
        (
          t('Kaufkraft', 'After inflation'),
          t('Die Werte sind durch die Verbraucherpreise geteilt. Über 100 kann man sich mehr leisten als 2015, unter 100 weniger.', 'The values are divided by consumer prices. Above 100 you can afford more than in 2015, below 100 less.'),
        ),
        (t('Löhne', 'Wages'), t('Bruttolöhne und -gehälter je Arbeitnehmer, einschließlich Teilzeit und Sonderzahlungen.', 'Gross wages and salaries per employee, including part-time work and bonuses.')),
        (
          t('Renten', 'Pensions'),
          t('Aktueller Rentenwert, also der Wert eines Rentenpunkts (bis 2022 West). Er zeigt die jährliche Rentenanpassung, nicht die Höhe einzelner Renten.',
              'The current pension value, that is the value of one pension point (until 2022 for western Germany). It shows the yearly adjustment, not the size of individual pensions.'),
        ),
        (
          t('Gewinne', 'Profits'),
          t('Überschuss der Kapitalgesellschaften nach Abschreibungen, vor Zinsen und Steuern, umgerechnet je Arbeitnehmer. Nur so sind Löhne und Gewinne vergleichbar, denn es gibt heute mehr Beschäftigte als 2015. Abschreibungen sind der Verschleiß von Maschinen und Gebäuden, und der ist stark im Preis gestiegen.',
              'Surplus of corporations after depreciation, before interest and taxes, per employee. Only then can wages and profits be compared, because there are more employees today than in 2015. Depreciation is the wear of machines and buildings, and its price has risen a lot.'),
        ),
        (t('Quellen', 'Sources'), t('Eurostat und Rentenwertbestimmungsverordnungen, eigene Berechnung.', 'Eurostat and the German pension value ordinances, own calculation.')),
      ]),
    ];
  }

  List<Widget> _sizes(Texts t) {
    final p = widget.profits;
    final (small, large) = (t('Klein und mittel', 'Small and medium'), t('Groß', 'Large'));
    String euros(double v) => t.german ? '${t.number(v, 1)}\u00a0€' : '€${t.number(v, 1)}';
    Widget chart(List<double> a, List<double> b, String Function(double) format, String label) => Panel(
      child: TrendChart(
        fromZero: true,
        periods: p.years,
        series: [ChartSeries(small, Palette.series[2], a), ChartSeries(large, Palette.series[1], b)],
        format: format,
        axisFormat: t.number,
        periodName: (y) => y,
        label: label,
      ),
    );
    return [
      Heading(t('Gewinn je 100 € Umsatz', 'Profit per €100 of turnover')),
      const SizedBox(height: 10),
      chart(p.small, p.large, euros, t('Liniendiagramm: Gewinn je 100 Euro Umsatz', 'Line chart: profit per 100 euros of turnover')),
      _Reading(
        t('${p.years.last} blieben kleinen und mittleren Unternehmen vor Steuern ${euros(p.small.last)} von 100 € Umsatz, großen ${euros(p.large.last)}.',
            'In ${p.years.last} small and medium companies kept ${euros(p.small.last)} of every €100 of turnover before tax, large ones ${euros(p.large.last)}.'),
      ),
      const SizedBox(height: 8),
      Heading(t('Gewinne insgesamt', 'Total profits')),
      const SizedBox(height: 4),
      Text(t('In Milliarden Euro, in Preisen von ${p.priceYear}', 'In billions of euros, at ${p.priceYear} prices'), style: mutedText),
      const SizedBox(height: 10),
      chart(p.smallTotal, p.largeTotal, t.euroBillions, t('Liniendiagramm: Gewinne in Milliarden Euro', 'Line chart: profits in billions of euros')),
      const SizedBox(height: 4),
      Details([
        (
          t('Größe', 'Size'),
          t('Klein und mittel heißt weniger als 50 Millionen Euro Umsatz im Jahr, groß alles darüber.', 'Small and medium means less than 50 million euros of turnover a year, large everything above.'),
        ),
        (
          t('Gewinn', 'Profit'),
          t('Jahresergebnis vor Gewinnsteuern aus den Bilanzen, hochgerechnet von der Deutschen Bundesbank. Banken, Versicherungen, Landwirtschaft und viele freie Berufe fehlen. Die Zahlen folgen anderen Regeln als die Gewinne unter „Kaufkraft“.',
              'Annual result before taxes on income from company accounts, extrapolated by the Deutsche Bundesbank. Banks, insurers, agriculture and many liberal professions are missing. The figures follow other rules than the profits under “After inflation”.'),
        ),
        (
          t('Vorsicht beim Vergleich', 'Compare with care'),
          t('In vielen kleinen Betrieben arbeiten die Inhaber selbst mit und zahlen sich keinen Lohn. Ihr Einkommen steckt dann im Gewinn. Deshalb wirkt der Gewinn kleiner Unternehmen höher.',
              'In many small businesses the owners work themselves and pay themselves no wage. Their income is then part of the profit. That makes the profit of small companies look higher.'),
        ),
      ]),
    ];
  }
}

class _Reading extends StatelessWidget {
  const _Reading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(top: 6, bottom: 8), child: Text(text, style: const TextStyle(fontSize: 15.5, height: 1.5)));
}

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
        axisFormat: (v) => t.number(v / 1e6, 1),
        periodName: t.monthName,
        label: t('Liniendiagramm: Arbeitslose und offene Stellen in Millionen', 'Line chart: unemployed people and vacancies in millions'),
      ),
      details: [
        (
          t('Offene Stellen', 'Vacancies'),
          t('Gezählt sind Stellen, die Arbeitgeber der Bundesagentur für Arbeit melden. Nach einer Befragung der Betriebe waren es im ${t.quarterName(all.periods.last)} insgesamt rund ${t.number(all.last('value') / 1e6, 1)} Millionen.',
              'Only vacancies that employers report to the Federal Employment Agency are counted. According to a survey of companies there were about ${t.number(all.last('value') / 1e6, 1)} million in total in ${t.quarterName(all.periods.last)}.'),
        ),
      ],
      links: [LinkButton(t('Mehr zum Arbeitsmarkt', 'More on the labour market (German)'), 'https://kungfubrot.github.io/Jobmarkt/')],
    );
  }
}
