/// The economy: eight figures at a glance, each with a page behind it.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'budget_page.dart';
import 'charts.dart';
import 'data.dart';
import 'debt_page.dart';
import 'pension_page.dart';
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
          onTap: () => open(_IncomePage(e, data.profits, data.shares)),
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

enum _IncomeView { real, nominal, sizes, shares }

class _IncomePage extends StatefulWidget {
  const _IncomePage(this.economy, this.profits, this.shares);

  final Economy economy;
  final SizeProfits profits;
  final Shares shares;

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
              _IncomeView.sizes: t('Klein, groß', 'By size'),
              _IncomeView.shares: t('DAX', 'DAX'),
            },
            onChanged: (v) => setState(() => _view = v),
          ),
          const SizedBox(height: 12),
          ...switch (_view) {
            _IncomeView.sizes => _sizes(t),
            _IncomeView.shares => _shares(t),
            _ => _development(t, real: _view == _IncomeView.real),
          },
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
            ? t('Jahr 2015 = 100, nach Abzug der Inflation. So viel kann man sich davon leisten. Gewinne im In- und Ausland.', 'Year 2015 = 100, after inflation. This is what the money can buy. Profits in Germany and abroad.')
            : t('Jahr 2015 = 100, ohne Rücksicht auf die Preise. Gewinne im In- und Ausland.', 'Year 2015 = 100, regardless of prices. Profits in Germany and abroad.'),
        style: mutedText,
      ),
      const SizedBox(height: 12),
      Panel(
        child: TrendChart(
          periods: years.periods,
          series: [
            ChartSeries(t('Löhne', 'Wages'), Palette.series[0], line('wages')),
            ChartSeries(t('Gewinne', 'Profits'), Palette.series[1], line('profits_world')),
            ChartSeries(t('Renten', 'Pensions'), Palette.series[2], line('pensions')),
            if (!real) ChartSeries(t('Preise', 'Prices'), Palette.series[3], line('prices')),
          ],
          format: (v) => t.number(v, 1),
          axisFormat: t.number,
          periodName: (p) => p,
          label: t('Liniendiagramm: Löhne, Gewinne und Renten, 2015 gleich 100', 'Line chart: wages, profits and pensions, 2015 equals 100'),
        ),
      ),
      Explain(
        t('Von 2015 bis ${years.periods.last}: Löhne ${change('wages')}, Renten ${change('pensions')}, Gewinne ${change('profits_world')}', 'From 2015 to ${years.periods.last}: wages ${change('wages')}, pensions ${change('pensions')}, profits ${change('profits_world')}') +
            (real
                ? t(', jeweils nach Abzug der Inflation. Zählt man nur die Gewinne im Inland, sind es ${change('profits')}. Gewinne schwanken von Jahr zu Jahr stark. Warum der DAX trotzdem steigt, steht unter „DAX“.', ', each after inflation. Counting only profits in Germany, it is ${change('profits')}. Profits vary a lot from year to year. Why the DAX rises all the same is explained under “DAX”.')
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
          t('Gewinne im Inland', 'Profits in Germany'),
          t('Überschuss der Kapitalgesellschaften in Deutschland nach Abschreibungen, vor Zinsen und Steuern. Abschreibungen sind der Verschleiß von Maschinen und Gebäuden, und der ist stark im Preis gestiegen.',
              'Surplus of corporations in Germany after depreciation, before interest and taxes. Depreciation is the wear of machines and buildings, and its price has risen a lot.'),
        ),
        (
          t('Gewinne im Ausland', 'Profits abroad'),
          t('Was Töchter deutscher Unternehmen dort nach Steuern verdienen, auch wenn das Geld im Ausland bleibt.', 'What subsidiaries of German companies earn there after taxes, even if the money stays abroad.'),
        ),
        (
          t('Je Arbeitnehmer', 'Per employee'),
          t('Beides zusammen ist durch die Zahl der Arbeitnehmer in Deutschland geteilt. Nur so sind Löhne und Gewinne vergleichbar, denn es gibt heute mehr Beschäftigte als 2015.',
              'The sum of both is divided by the number of employees in Germany. Only then can wages and profits be compared, because there are more employees today than in 2015.'),
        ),
        (t('Quellen', 'Sources'), t('Eurostat und Rentenwertbestimmungsverordnungen, eigene Berechnung.', 'Eurostat and the German pension value ordinances, own calculation.')),
      ]),
    ];
  }

  List<Widget> _shares(Texts t) {
    final s = widget.shares;
    final (shares, profits) = (s.real(s.shares), s.real(s.profits));
    String change(List<double> v) => t.signedPercent(v.last - 100, 0);
    String share(int i) => t.percent(s.abroadShare(i), 0);
    final (home, abroad) = (t.euroBillions(s.home.last), t.euroBillions(s.abroad.last));
    return [
      Heading(t('Warum steigt der DAX viel stärker als die Gewinne?', 'Why does the DAX rise far more than profits?')),
      const SizedBox(height: 4),
      Text(
        t('Jahr 2015 = 100, nach Abzug der Inflation. Aktienkurse ohne Dividenden, Gewinne aller Kapitalgesellschaften im In- und Ausland.', 'Year 2015 = 100, after inflation. Share prices without dividends, profits of all corporations in Germany and abroad.'),
        style: mutedText,
      ),
      const SizedBox(height: 12),
      Panel(
        child: TrendChart(
          periods: s.years,
          series: [
            ChartSeries(t('Aktienkurse', 'Share prices'), Palette.series[0], shares),
            ChartSeries(t('Gewinne', 'Profits'), Palette.series[1], profits),
          ],
          format: (v) => t.number(v, 1),
          axisFormat: t.number,
          periodName: (p) => p,
          label: t('Liniendiagramm: deutsche Aktienkurse und Gewinne nach Abzug der Inflation, 2015 gleich 100', 'Line chart: German share prices and profits after inflation, 2015 equals 100'),
        ),
      ),
      Explain(
        t('Von 2015 bis ${s.years.last}: Aktienkurse ${change(shares)}, Gewinne ${change(profits)}. Ohne Inflation und Dividenden sind Aktien also viel weniger gestiegen als der DAX. ${s.years.last} verdienten die Unternehmen $home im Inland und $abroad im Ausland. Der Anteil des Auslands stieg seit 2015 von ${share(0)} auf ${share(s.years.length - 1)}.',
            'From 2015 to ${s.years.last}: share prices ${change(shares)}, profits ${change(profits)}. So without inflation and dividends, shares rose far less than the DAX. In ${s.years.last} companies earned $home in Germany and $abroad abroad. The share from abroad has risen from ${share(0)} to ${share(s.years.length - 1)} since 2015.'),
      ),
      Heading(t('Vier Gründe', 'Four reasons')),
      const SizedBox(height: 10),
      Points([
        (
          t('Der DAX zählt Dividenden mit', 'The DAX includes dividends'),
          t('Er tut so, als würden alle Ausschüttungen sofort wieder angelegt. Deshalb stieg er von Ende 2015 bis Ende 2025 um 128 %, viel stärker als die Kurse selbst.', 'It assumes that every dividend is reinvested at once. That is why it rose by 128% from the end of 2015 to the end of 2025, far more than the prices themselves.'),
        ),
        (t('Die Inflation steckt noch im DAX', 'The DAX still contains inflation'), t('Im Bild ist sie herausgerechnet.', 'In the chart it is taken out.')),
        (
          t('Der DAX, das sind nur 40 Konzerne', 'The DAX is only 40 large companies'),
          t('Sie verdienen vor allem im Ausland, und dort sind die Gewinne viel stärker gestiegen als hier. Das Bild zählt alle Kapitalgesellschaften in Deutschland und ihre Töchter im Ausland.', 'They earn mostly abroad, where profits have risen far more than here. The chart counts all corporations in Germany and their subsidiaries abroad.'),
        ),
        (
          t('Kurse sind Erwartungen', 'Prices are expectations'),
          t('Anleger zahlen für die Gewinne, die sie in den nächsten Jahren erwarten. 2025 stieg der DAX um 23 %, obwohl die Gewinne der Konzerne nach einer Auswertung von EY um 4 % sanken.', 'Investors pay for the profits they expect in the coming years. In 2025 the DAX rose by 23%, although the profits of its companies fell by 4% according to an analysis by EY.'),
        ),
      ]),
      Details([
        (
          t('Aktienkurse', 'Share prices'),
          t('Kurse deutscher Aktien ohne Dividenden, Durchschnitt des Jahres. Quelle: OECD. Es ist nicht der DAX selbst.', 'Prices of German shares without dividends, average of the year. Source: OECD. This is not the DAX itself.'),
        ),
        (
          t('Gewinne', 'Profits'),
          t('Dieselben Gewinne wie unter „Kaufkraft“, im Inland und im Ausland. Hier zählt die Summe. Dort ist sie durch die Zahl der Arbeitnehmer geteilt und liegt deshalb niedriger. Quelle: Eurostat.',
              'The same profits as under “After inflation”, in Germany and abroad. Here the total counts. There it is divided by the number of employees and is therefore lower. Source: Eurostat.'),
        ),
      ]),
      LinkButton(t('Auswertung von EY', 'Analysis by EY (German)'), 'https://www.ey.com/de_de/newsroom/2026/03/ey-analyse-dax40-gesamtjahr-2025'),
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
      Explain(
        t('Höher heißt: Vom Umsatz bleibt mehr übrig. ${p.years.last} blieben kleinen und mittleren Unternehmen vor Steuern ${euros(p.small.last)} von 100 € Umsatz, großen ${euros(p.large.last)}.',
            'Higher means that more of the turnover is left. In ${p.years.last} small and medium companies kept ${euros(p.small.last)} of every €100 of turnover before tax, large ones ${euros(p.large.last)}.'),
      ),
      const SizedBox(height: 8),
      Heading(t('Gewinne insgesamt', 'Total profits')),
      const SizedBox(height: 4),
      Text(t('In Milliarden Euro, in Preisen von ${p.priceYear}', 'In billions of euros, at ${p.priceYear} prices'), style: mutedText),
      const SizedBox(height: 10),
      chart(p.smallTotal, p.largeTotal, t.euroBillions, t('Liniendiagramm: Gewinne in Milliarden Euro', 'Line chart: profits in billions of euros')),
      Explain(
        t('${p.years.last} verdienten kleine und mittlere Unternehmen zusammen ${t.euroBillions(p.smallTotal.last)}, große ${t.euroBillions(p.largeTotal.last)}. Die Gewinne der großen schwanken stärker.',
            'In ${p.years.last} small and medium companies together earned ${t.euroBillions(p.smallTotal.last)}, large ones ${t.euroBillions(p.largeTotal.last)}. The profits of large companies vary more.'),
      ),
      Details([
        (
          t('Größe', 'Size'),
          t('Klein und mittel heißt weniger als 50 Millionen Euro Umsatz im Jahr, groß alles darüber.', 'Small and medium means less than 50 million euros of turnover a year, large everything above.'),
        ),
        (
          t('Gewinn', 'Profit'),
          t('Jahresergebnis vor Gewinnsteuern aus den Bilanzen, hochgerechnet von der Deutschen Bundesbank. Banken, Versicherungen, Landwirtschaft und viele freie Berufe fehlen. Gewinne von Töchtern im Ausland zählen mit, sobald sie nach Deutschland ausgeschüttet werden. Die Zahlen folgen anderen Regeln als die Gewinne unter „Kaufkraft“.',
              'Annual result before taxes on income from company accounts, extrapolated by the Deutsche Bundesbank. Banks, insurers, agriculture and many liberal professions are missing. Profits of subsidiaries abroad count once they are paid out to Germany. The figures follow other rules than the profits under “After inflation”.'),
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
      links: [LinkButton(t('Mehr zum Arbeitsmarkt', 'More on the labour market (German)'), 'https://kungfubrot.github.io/Jobmarkt/')],
    );
  }
}
