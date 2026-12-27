/// Wages and pensions since 1970: growth next to the economy, euros a month, and the share of labour.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'charts.dart';
import 'data.dart';
import 'texts.dart';
import 'ui.dart';

class IncomePage extends StatefulWidget {
  const IncomePage(this.long, {super.key});

  final Generations long;

  @override
  State<IncomePage> createState() => _IncomePageState();
}

class _IncomePageState extends State<IncomePage> {
  bool _inEuros = false;
  bool _perPerson = true;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t('Löhne und Renten', 'Wages and pensions'))),
      body: ListView(
        key: PageStorageKey('income$_inEuros'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          Choice<bool>(selected: _inEuros, options: {false: t('Veränderung', 'Change'), true: t('In Euro', 'In euros')}, onChanged: (v) => setState(() => _inEuros = v)),
          const SizedBox(height: 12),
          ...(_inEuros ? _euros(t) : _growth(t)),
        ],
      ),
    );
  }

  ChartSeries _wages(Texts t, List<double?> values) => ChartSeries(t('Löhne', 'Wages'), Palette.series[0], values);
  ChartSeries _pensions(Texts t, List<double?> values) => ChartSeries(t('Renten', 'Pensions'), Palette.series[2], values);

  List<Widget> _growth(Texts t) {
    final d = widget.long;
    List<double> grown(List<double> values) => [for (final v in values) v - 100];
    String now(List<double> values) => t.signedPercent(values.last - 100, 0);
    final output = _perPerson ? d.perPerson : d.perWorker;
    final share = d.labourShare;
    final (high, low) = (share.reduce(math.max), share.reduce(math.min));
    final (highYear, lowYear) = (d.years[share.indexOf(high)], d.years[share.indexOf(low)]);
    return [
      Text(t('Veränderung seit 1970 in Prozent, nach Abzug der Inflation', 'Change since 1970 in percent, after inflation'), style: mutedText),
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        children: [
          for (final person in [true, false])
            ChoiceChip(
              label: Text(person ? t('Wirtschaft je Einwohner', 'Economy per person') : t('Je Erwerbstätigen', 'Per worker')),
              selected: person == _perPerson,
              onSelected: (_) => setState(() => _perPerson = person),
            ),
        ],
      ),
      const SizedBox(height: 8),
      Panel(
        child: TrendChart(
          periods: d.years,
          series: [
            ChartSeries(_perPerson ? t('Wirtschaft je Einwohner', 'Economy per person') : t('Wirtschaft je Erwerbstätigen', 'Economy per worker'), Palette.series[3], grown(output)),
            _wages(t, grown(d.wage)),
            _pensions(t, grown(d.pension)),
          ],
          format: t.change,
          axisFormat: t.change,
          periodName: (p) => p,
          label: t('Liniendiagramm: Veränderung der Wirtschaftsleistung, Löhne und Renten seit 1970', 'Line chart: change in output, wages and pensions since 1970'),
        ),
      ),
      Explain(
        (_perPerson
                ? t('Seit 1970 nach Abzug der Inflation: Wirtschaftsleistung je Einwohner ${now(output)}, Löhne ${now(d.wage)}, Renten ${now(d.pension)}. Ein Teil des Abstands zu den Löhnen entsteht, weil heute ein größerer Teil der Bevölkerung arbeitet, oft in Teilzeit. ',
                    'Since 1970, after inflation: output per person ${now(output)}, wages ${now(d.wage)}, pensions ${now(d.pension)}. Part of the gap to wages arises because a larger part of the population works today, often part-time. ')
                : t('Seit 1970 nach Abzug der Inflation: Wirtschaftsleistung je Erwerbstätigen ${now(output)}, Löhne ${now(d.wage)}, Renten ${now(d.pension)}. Löhne und Wirtschaftsleistung sind heute ähnlich stark gewachsen. In den 2000er-Jahren waren die Löhne deutlich zurückgefallen. ',
                    'Since 1970, after inflation: output per worker ${now(output)}, wages ${now(d.wage)}, pensions ${now(d.pension)}. Wages and output have grown by a similar amount today. In the 2000s wages had fallen clearly behind. ')) +
            t('Die Renten sind seit 1990 nur etwa so stark gestiegen wie die Preise.', 'Since 1990 pensions have only risen about as much as prices.'),
      ),
      Heading(t('Welcher Teil geht an die Beschäftigten?', 'Which part goes to those who work?')),
      const SizedBox(height: 4),
      Text(t('Anteil der Arbeitseinkommen an der Wirtschaftsleistung', 'Share of labour income in output'), style: mutedText),
      const SizedBox(height: 10),
      Panel(
        child: TrendChart(
          periods: d.years,
          series: [ChartSeries(t('Anteil der Beschäftigten', 'Share of labour'), Palette.series[0], share)],
          format: t.percent,
          axisFormat: t.percent,
          periodName: (p) => p,
          label: t('Liniendiagramm: Anteil der Arbeitseinkommen an der Wirtschaftsleistung', 'Line chart: share of labour income in output'),
        ),
      ),
      Explain(
        t('Von 100 € Wirtschaftsleistung gehen ${d.years.last} rund ${t.number(share.last)} € an die Menschen, die dafür arbeiten. Am höchsten war der Anteil $highYear mit ${t.percent(high, 0)}, am niedrigsten $lowYear mit ${t.percent(low, 0)}. Seitdem ist er wieder gestiegen, aber nicht auf den alten Stand.',
            'Of every €100 of output, about €${t.number(share.last)} went to the people who work for it in ${d.years.last}. The share was highest in $highYear at ${t.percent(high, 0)} and lowest in $lowYear at ${t.percent(low, 0)}. Since then it has risen again, but not to its old level.'),
      ),
      Details([
        (
          t('Wirtschaftsleistung', 'Output'),
          t('Bruttoinlandsprodukt, geteilt durch alle Einwohner oder durch alle, die arbeiten.', 'Gross domestic product, divided by all inhabitants or by everyone who works.'),
        ),
        (t('Löhne', 'Wages'), t('Bruttolöhne je Arbeitnehmer, einschließlich Teilzeit.', 'Gross wages per employee, including part-time work.')),
        (
          t('Standardrente', 'Standard pension'),
          t('Bruttorente nach 45 Jahren mit Durchschnittslohn, bis 2022 West. Tatsächliche Renten sind oft niedriger, weil viele kürzer eingezahlt haben.',
              'Gross pension after 45 years on average pay, until 2022 for western Germany. Actual pensions are often lower, because many people paid in for fewer years.'),
        ),
        (
          t('Arbeitseinkommen', 'Labour income'),
          t('Löhne einschließlich der Sozialbeiträge der Arbeitgeber. Für Selbstständige ist der Durchschnittslohn angesetzt. Der Rest sind Gewinne, Zinsen, Mieten und der Verschleiß von Maschinen und Gebäuden.',
              'Wages including the social contributions of employers. For the self-employed the average wage is used. The rest is profits, interest, rents and the wear of machines and buildings.'),
        ),
        (
          t('West und Ost', 'West and east'),
          t('Bis 1991 Westdeutschland, danach ganz Deutschland. Die Reihen in Prozent sind so verbunden, dass die Einheit selbst keinen Sprung macht. Unter „In Euro“ ist er zu sehen.', 'Western Germany until 1991, then all of Germany. The series in percent are joined so that reunification itself makes no jump. Under “In euros” you can see it.'),
        ),
        (
          t('Quellen', 'Sources'),
          t('Eurostat, Europäische Kommission (AMECO), Sozialgesetzbuch VI, Deutsche Bundesbank, Johannes Steffen: Die Rentenanpassung. Eigene Berechnung.',
              'Eurostat, European Commission (AMECO), German Social Code VI, Deutsche Bundesbank, Johannes Steffen: Die Rentenanpassung. Own calculation.'),
        ),
      ]),
    ];
  }

  // ---------------------------------------------------------------- euros a month

  List<Widget> _euros(Texts t) {
    final d = widget.long;
    final (first, last) = (d.years.first, d.years.last);
    String about(double v) => t.euro((v / 10).round() * 10);
    return [
      Text(t('Brutto im Monat, umgerechnet in Preise von $last', 'Before tax, a month, converted to $last prices'), style: mutedText),
      const SizedBox(height: 12),
      Panel(
        child: TrendChart(
          fromZero: true,
          periods: d.years,
          series: [_wages(t, d.wageMonth), _pensions(t, d.pensionMonth)],
          format: t.euro,
          axisFormat: t.number,
          periodName: (p) => p,
          label: t('Liniendiagramm: durchschnittlicher Bruttolohn und Standardrente im Monat seit 1970', 'Line chart: average gross wage and standard pension a month since 1970'),
        ),
      ),
      Explain(
        t('Ein durchschnittlicher Lohn lag $first bei ${about(d.wageMonth.first)} im Monat, $last bei ${about(d.wageMonth.last)}. Eine Rente nach 45 Jahren mit Durchschnittslohn stieg von ${about(d.pensionMonth.first)} auf ${about(d.pensionMonth.last)}, alles in heutiger Kaufkraft. 1991 fällt die Linie der Löhne, weil ab dann Ostdeutschland mitzählt, wo die Löhne niedriger waren.',
            'An average wage was ${about(d.wageMonth.first)} a month in $first and ${about(d.wageMonth.last)} in $last. A pension after 45 years on average pay rose from ${about(d.pensionMonth.first)} to ${about(d.pensionMonth.last)}, all in today’s purchasing power. In 1991 the line of wages falls because eastern Germany, where wages were lower, is counted from then on.'),
      ),
      Details([
        (t('Löhne', 'Wages'), t('Durchschnitt aller Arbeitnehmer, auch in Teilzeit, mit Sonderzahlungen, vor Steuern und Sozialbeiträgen.', 'Average of all employees, including part-time work and bonuses, before taxes and social contributions.')),
        (
          t('Renten', 'Pensions'),
          t('Standardrente: Bruttorente nach 45 Jahren mit Durchschnittslohn, bis 2022 West. Tatsächliche Renten sind oft niedriger, weil viele kürzer eingezahlt haben.',
              'Standard pension: gross pension after 45 years on average pay, until 2022 for western Germany. Actual pensions are often lower, because many people paid in for fewer years.'),
        ),
        (
          t('Quellen', 'Sources'),
          t('Bis 1990 Sozialgesetzbuch VI und Johannes Steffen: Die Rentenanpassung, danach Eurostat und Rentenwertbestimmungsverordnungen. Mit den Verbraucherpreisen der Deutschen Bundesbank umgerechnet.',
              'Until 1990 German Social Code VI and Johannes Steffen: Die Rentenanpassung, then Eurostat and the German pension value ordinances. Converted with consumer prices of the Deutsche Bundesbank.'),
        ),
      ]),
    ];
  }
}
