/// Wages, pensions and profits: growth since 2015 and 1970, their size in euros, and share prices.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'charts.dart';
import 'data.dart';
import 'texts.dart';
import 'ui.dart';

enum _View { recent, long, euros, shares }

class IncomePage extends StatefulWidget {
  const IncomePage(this.economy, this.shares, this.long, {super.key});

  final Economy economy;
  final Shares shares;
  final Generations long;

  @override
  State<IncomePage> createState() => _IncomePageState();
}

class _IncomePageState extends State<IncomePage> {
  _View _view = _View.recent;
  bool _perPerson = true;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t('Löhne, Renten, Gewinne', 'Wages, pensions, profits'))),
      body: ListView(
        key: PageStorageKey('income${_view.name}'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          Choice<_View>(
            selected: _view,
            options: {_View.recent: t('Seit 2015', 'Since 2015'), _View.long: t('Seit 1970', 'Since 1970'), _View.euros: t('In Euro', 'In euros'), _View.shares: 'DAX'},
            onChanged: (v) => setState(() => _view = v),
          ),
          const SizedBox(height: 12),
          ...switch (_view) {
            _View.recent => _recent(t),
            _View.long => _long(t),
            _View.euros => _euros(t),
            _View.shares => _shares(t),
          },
        ],
      ),
    );
  }

  ChartSeries _wages(Texts t, List<double?> values) => ChartSeries(t('Löhne', 'Wages'), Palette.series[0], values);
  ChartSeries _profits(Texts t, List<double?> values) => ChartSeries(t('Reine Gewinne', 'Profits after costs'), Palette.series[1], values);
  ChartSeries _pensions(Texts t, List<double?> values) => ChartSeries(t('Renten', 'Pensions'), Palette.series[2], values);

  // ---------------------------------------------------------------- since 2015

  List<Widget> _recent(Texts t) {
    final e = widget.economy;
    final last = e.incomeYears.periods.last;
    String now(String key) => t.signedPercent(e.grown(key).last!, 0);
    String nominal(String key) => t.signedPercent(e.incomeYears.last(key) - 100, 0);
    return [
      Text(t('Veränderung seit 2015 in Prozent, nach Abzug der Inflation. Reine Gewinne: was nach allen Kosten übrig bleibt, im In- und Ausland.', 'Change since 2015 in percent, after inflation. Profits after costs: what is left after all costs, in Germany and abroad.'), style: mutedText),
      const SizedBox(height: 12),
      Panel(
        child: TrendChart(
          periods: e.incomeYears.periods,
          series: [_wages(t, e.grown('wages')), _profits(t, e.grown('profits_world')), _pensions(t, e.grown('pensions')), ChartSeries(t('Umsatz', 'Turnover'), Palette.series[3], e.grown('turnover'))],
          format: t.signedPercent,
          axisFormat: t.change,
          periodName: (p) => p,
          label: t('Liniendiagramm: Veränderung der Löhne, Gewinne, Renten und des Umsatzes seit 2015, nach Abzug der Inflation', 'Line chart: change in wages, profits, pensions and turnover since 2015, after inflation'),
        ),
      ),
      Explain(
        t('Von 2015 bis $last: Löhne ${now('wages')}, Renten ${now('pensions')}, Umsatz der Unternehmen ${now('turnover')}, reine Gewinne ${now('profits_world')}, jeweils nach Abzug der Inflation. Die Linien zeigen nur, was gewachsen ist, nicht was größer ist. Das siehst du unter „In Euro“. Zählt man nur die Gewinne im Inland, sind es ${now('profits')}.',
            'From 2015 to $last: wages ${now('wages')}, pensions ${now('pensions')}, turnover of companies ${now('turnover')}, profits after costs ${now('profits_world')}, each after inflation. The lines only show what has grown, not what is larger. You can see that under “In euros”. Counting only profits in Germany, it is ${now('profits')}.'),
      ),
      Details([
        (
          t('Nach Abzug der Inflation', 'After inflation'),
          t('Die Werte sind durch die Verbraucherpreise geteilt. Über null kann man sich mehr leisten als 2015, unter null weniger. Mit Inflation sind es: Löhne ${nominal('wages')}, Renten ${nominal('pensions')}, Gewinne ${nominal('profits_world')}, Preise ${nominal('prices')}.',
              'The values are divided by consumer prices. Above zero you can afford more than in 2015, below zero less. With inflation it is: wages ${nominal('wages')}, pensions ${nominal('pensions')}, profits ${nominal('profits_world')}, prices ${nominal('prices')}.'),
        ),
        (t('Löhne', 'Wages'), t('Bruttolöhne und -gehälter je Arbeitnehmer, einschließlich Teilzeit und Sonderzahlungen.', 'Gross wages and salaries per employee, including part-time work and bonuses.')),
        (
          t('Renten', 'Pensions'),
          t('Aktueller Rentenwert, also der Wert eines Rentenpunkts (bis 2022 West). Er zeigt die jährliche Rentenanpassung, nicht die Höhe einzelner Renten.',
              'The current pension value, that is the value of one pension point (until 2022 for western Germany). It shows the yearly adjustment, not the size of individual pensions.'),
        ),
        (
          t('Umsatz', 'Turnover'),
          t('Was Kapitalgesellschaften in Deutschland verkaufen. Davon müssen sie noch alle Kosten bezahlen. Bei Händlern zählt nur die Spanne zwischen Einkauf und Verkauf.',
              'What corporations in Germany sell. They still have to pay all their costs from it. For traders only the margin between buying and selling counts.'),
        ),
        ..._profitDetails(t),
        (
          t('Je Arbeitnehmer', 'Per employee'),
          t('Löhne, Umsatz und Gewinne sind durch die Zahl der Arbeitnehmer in Deutschland geteilt, denn es gibt heute mehr Beschäftigte als 2015. Unter „In Euro“ steht die Summe.',
              'Wages, turnover and profits are divided by the number of employees in Germany, because there are more employees today than in 2015. Under “In euros” you see the total.'),
        ),
        (t('Quellen', 'Sources'), t('Eurostat und Rentenwertbestimmungsverordnungen, eigene Berechnung.', 'Eurostat and the German pension value ordinances, own calculation.')),
      ]),
    ];
  }

  List<(String, String)> _profitDetails(Texts t) => [
    (
      t('Reine Gewinne im Inland', 'Profits in Germany'),
      t('Überschuss der Kapitalgesellschaften in Deutschland nach allen Kosten und Abschreibungen, vor Zinsen und Steuern. Abschreibungen sind der Verschleiß von Maschinen und Gebäuden, und der ist stark im Preis gestiegen.',
          'Surplus of corporations in Germany after all costs and depreciation, before interest and taxes. Depreciation is the wear of machines and buildings, and its price has risen a lot.'),
    ),
    (
      t('Reine Gewinne im Ausland', 'Profits abroad'),
      t('Was Töchter deutscher Unternehmen dort nach Steuern verdienen, auch wenn das Geld im Ausland bleibt.', 'What subsidiaries of German companies earn there after taxes, even if the money stays abroad.'),
    ),
  ];

  // ---------------------------------------------------------------- since 1970

  List<Widget> _long(Texts t) {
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
            _profits(t, grown(d.profit)),
            _pensions(t, grown(d.pension)),
          ],
          format: t.change,
          axisFormat: t.change,
          periodName: (p) => p,
          label: t('Liniendiagramm: Veränderung der Wirtschaftsleistung, Löhne, Gewinne und Renten seit 1970', 'Line chart: change in output, wages, profits and pensions since 1970'),
        ),
      ),
      Explain(
        (_perPerson
                ? t('Seit 1970 nach Abzug der Inflation: Wirtschaftsleistung je Einwohner ${now(output)}, Löhne ${now(d.wage)}, Standardrente ${now(d.pension)}, reine Gewinne ${now(d.profit)}. Ein Teil des Abstands zu den Löhnen entsteht, weil heute ein größerer Teil der Bevölkerung arbeitet, oft in Teilzeit. ',
                    'Since 1970, after inflation: output per person ${now(output)}, wages ${now(d.wage)}, standard pension ${now(d.pension)}, profits ${now(d.profit)}. Part of the gap to wages arises because a larger part of the population works today, often part-time. ')
                : t('Seit 1970 nach Abzug der Inflation: Wirtschaftsleistung je Erwerbstätigen ${now(output)}, Löhne ${now(d.wage)}, Standardrente ${now(d.pension)}, reine Gewinne ${now(d.profit)}. Löhne und Wirtschaftsleistung sind heute ähnlich stark gewachsen. In den 2000er-Jahren waren die Löhne deutlich zurückgefallen. ',
                    'Since 1970, after inflation: output per worker ${now(output)}, wages ${now(d.wage)}, standard pension ${now(d.pension)}, profits ${now(d.profit)}. Wages and output have grown by a similar amount today. In the 2000s wages had fallen clearly behind. ')) +
            t('Die Gewinne schwanken am stärksten: Mitte der 1970er- und Anfang der 1980er-Jahre lagen sie unter dem Stand von 1970, vor der Finanzkrise stiegen sie kräftig.', 'Profits vary the most: in the mid-1970s and early 1980s they were below their level of 1970, before the financial crisis they rose sharply.'),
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
          t('Gewinne', 'Profits'),
          t('Gewinne, Zinsen und Mieten der ganzen Wirtschaft nach Abschreibungen, je Arbeitnehmer. Dazu kommen Einkünfte aus dem Ausland, abzüglich der Zahlungen dorthin. Für 1970 gibt es keine Zahlen nur für Unternehmen, deshalb zählt hier mehr mit als unter „Seit 2015“. Was Selbstständige für ihre eigene Arbeit bekommen, ist abgezogen.',
              'Profits, interest and rents of the whole economy after depreciation, per employee. Income from abroad is added, payments abroad are deducted. For 1970 there are no figures for companies alone, so more is counted here than under “Since 2015”. What the self-employed earn for their own work is deducted.'),
        ),
        (
          t('Arbeitseinkommen', 'Labour income'),
          t('Löhne einschließlich der Sozialbeiträge der Arbeitgeber. Für Selbstständige ist der Durchschnittslohn angesetzt. Der Rest sind Gewinne, Zinsen, Mieten und der Verschleiß von Maschinen und Gebäuden.',
              'Wages including the social contributions of employers. For the self-employed the average wage is used. The rest is profits, interest, rents and the wear of machines and buildings.'),
        ),
        (
          t('West und Ost', 'West and east'),
          t('Bis 1991 Westdeutschland, danach ganz Deutschland. Die Reihen sind so verbunden, dass die Einheit selbst keinen Sprung macht.', 'Western Germany until 1991, then all of Germany. The series are joined so that reunification itself makes no jump.'),
        ),
        (
          t('Quellen', 'Sources'),
          t('Eurostat, Europäische Kommission (AMECO), Sozialgesetzbuch VI, Deutsche Bundesbank, Johannes Steffen: Die Rentenanpassung. Eigene Berechnung.',
              'Eurostat, European Commission (AMECO), German Social Code VI, Deutsche Bundesbank, Johannes Steffen: Die Rentenanpassung. Own calculation.'),
        ),
      ]),
    ];
  }

  // ---------------------------------------------------------------- in euros

  List<Widget> _euros(Texts t) {
    final e = widget.economy;
    final (wages, profits, pensions) = (e.billions('wages'), e.billions('profits'), e.billions('pensions'));
    final years = e.incomeBillions.periods;
    final employees = e.incomeBillions.last('employees');
    final average = t.euro((e.incomeBillions.last('wages') / employees * 10).round() * 100);
    final paid = pensions.lastIndexWhere((v) => v != null);
    final c = e.costs;
    String n(double v) => t.number(v);
    return [
      Heading(t('So groß sind Löhne, Renten und Gewinne', 'How large wages, pensions and profits are')),
      const SizedBox(height: 4),
      Text(t('Alle zusammen, in Milliarden Euro, in Preisen von ${years.last}', 'All of them together, in billions of euros, at ${years.last} prices'), style: mutedText),
      const SizedBox(height: 12),
      Panel(
        child: TrendChart(
          fromZero: true,
          periods: years,
          series: [_wages(t, wages), _profits(t, profits), _pensions(t, pensions)],
          format: t.euroBillions,
          axisFormat: t.number,
          periodName: (p) => p,
          label: t('Liniendiagramm: alle Löhne, Gewinne und Renten in Milliarden Euro', 'Line chart: all wages, profits and pensions in billions of euros'),
        ),
      ),
      Explain(
        t('${years.last} bekamen ${t.number(employees)} Millionen Arbeitnehmer zusammen ${t.euroBillions(wages.last!)} Lohn, im Schnitt rund $average brutto im Jahr. Die reinen Gewinne der Unternehmen lagen bei ${t.euroBillions(profits.last!)}. Renten und Pensionen machten ${years[paid]} rund ${t.euroBillions(pensions[paid]!)} aus. Die Löhne sind zusammen viel größer, weil so viele Menschen davon leben. Gewinn ist nur, was den Unternehmen nach Löhnen, Material und Verschleiß übrig bleibt.',
            'In ${years.last} ${t.number(employees)} million employees together received ${t.euroBillions(wages.last!)} in wages, on average about $average gross a year. Profits of companies after costs came to ${t.euroBillions(profits.last!)}. Pensions came to about ${t.euroBillions(pensions[paid]!)} in ${years[paid]}. Wages are much larger in total because so many people live on them. Profit is only what is left to companies after wages, materials and wear.'),
      ),
      Heading(t('Was reiner Gewinn heißt', 'What profit after costs means')),
      const SizedBox(height: 4),
      Text(t('Was Unternehmen in Deutschland einnehmen und was nach allen Kosten übrig bleibt', 'What companies in Germany take in and what is left after all costs'), style: mutedText),
      const SizedBox(height: 12),
      Panel(
        child: SplitBars(
          groups: [
            (t('Material, Energie und Dienste', 'Materials, energy and services'), const Color(0xFF3D4557)),
            (t('Löhne', 'Wages'), Palette.series[0]),
            (t('Verschleiß', 'Wear'), const Color(0xFF5F6A80)),
            (t('Reiner Gewinn', 'Profit after costs'), Palette.series[1]),
          ],
          rows: [(t('100\u00a0€ Umsatz, ${c.year}', '€100 of turnover, ${c.year}'), [c.purchases, c.wages, c.wear, c.profit])],
          named: const [1, 3],
          format: (v) => t.percent(v, v < 10 ? 1 : 0),
        ),
      ),
      Explain(
        t('Von 100\u00a0€ Umsatz blieben den Unternehmen ${c.year} rund ${n(c.profit)}\u00a0€ als reiner Gewinn. ${n(c.purchases)}\u00a0€ gingen an Lieferanten, ${n(c.wages)}\u00a0€ an die Beschäftigten, ${n(c.wear)}\u00a0€ kostete der Verschleiß von Maschinen und Gebäuden. Vom reinen Gewinn gehen noch Zinsen und Steuern ab.',
            'Of every €100 of turnover, companies kept about €${n(c.profit)} as profit after costs in ${c.year}. €${n(c.purchases)} went to suppliers, €${n(c.wages)} to employees, and €${n(c.wear)} was the wear of machines and buildings. Interest and taxes still have to be paid from this profit.'),
      ),
      Details([
        (t('Löhne', 'Wages'), t('Bruttolöhne und -gehälter aller Arbeitnehmer, ohne die Sozialbeiträge der Arbeitgeber.', 'Gross wages and salaries of all employees, without the social contributions of employers.')),
        ..._profitDetails(t),
        (
          t('Renten', 'Pensions'),
          t('Alle gesetzlichen Renten, Beamtenpensionen und Renten an Hinterbliebene. Diese Zahl erscheint ein Jahr später.', 'All statutory pensions, pensions of civil servants and pensions for widows and orphans. This figure is published a year later.'),
        ),
        (
          t('100\u00a0€ Umsatz', '€100 of turnover'),
          t('Alle Kapitalgesellschaften in Deutschland, mit Banken und Versicherungen. Bei Händlern zählt nur die Spanne zwischen Einkauf und Verkauf. Löhne sind hier mit den Sozialbeiträgen der Arbeitgeber gerechnet. Unter Material stecken auch Steuern auf die Produktion, abzüglich der Subventionen.',
              'All corporations in Germany, including banks and insurers. For traders only the margin between buying and selling counts. Wages here include the social contributions of employers. Materials also include taxes on production, less subsidies.'),
        ),
        (t('Quelle', 'Source'), t('Eurostat, mit den Verbraucherpreisen umgerechnet.', 'Eurostat, converted with consumer prices.')),
      ]),
    ];
  }

  // ---------------------------------------------------------------- share prices

  List<Widget> _shares(Texts t) {
    final s = widget.shares;
    List<double> grown(List<double> values) => [for (final v in s.real(values)) v - 100];
    final (shares, profits) = (grown(s.shares), grown(s.profits));
    String change(List<double> v) => t.signedPercent(v.last, 0);
    String share(int i) => t.percent(s.abroadShare(i), 0);
    final (home, abroad) = (t.euroBillions(s.home.last), t.euroBillions(s.abroad.last));
    return [
      Heading(t('Warum steigt der DAX viel stärker als die Gewinne?', 'Why does the DAX rise far more than profits?')),
      const SizedBox(height: 4),
      Text(
        t('Veränderung seit 2015 in Prozent, nach Abzug der Inflation. Aktienkurse ohne Dividenden, Gewinne aller Kapitalgesellschaften im In- und Ausland.', 'Change since 2015 in percent, after inflation. Share prices without dividends, profits of all corporations in Germany and abroad.'),
        style: mutedText,
      ),
      const SizedBox(height: 12),
      Panel(
        child: TrendChart(
          periods: s.years,
          series: [
            ChartSeries(t('Aktienkurse', 'Share prices'), Palette.series[0], shares),
            _profits(t, profits),
          ],
          format: t.signedPercent,
          axisFormat: t.change,
          periodName: (p) => p,
          label: t('Liniendiagramm: Veränderung deutscher Aktienkurse und Gewinne seit 2015, nach Abzug der Inflation', 'Line chart: change in German share prices and profits since 2015, after inflation'),
        ),
      ),
      Explain(
        t('Von 2015 bis ${s.years.last}: Aktienkurse ${change(shares)}, reine Gewinne ${change(profits)}. Ohne Inflation und Dividenden sind Aktien also viel weniger gestiegen als der DAX. ${s.years.last} verdienten die Unternehmen $home im Inland und $abroad im Ausland. Der Anteil des Auslands stieg seit 2015 von ${share(0)} auf ${share(s.years.length - 1)}.',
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
          t('Dieselben Gewinne wie unter „Seit 2015“, im Inland und im Ausland. Hier zählt die Summe. Dort ist sie durch die Zahl der Arbeitnehmer geteilt und liegt deshalb niedriger. Quelle: Eurostat.',
              'The same profits as under “Since 2015”, in Germany and abroad. Here the total counts. There it is divided by the number of employees and is therefore lower. Source: Eurostat.'),
        ),
      ]),
      LinkButton(t('Auswertung von EY', 'Analysis by EY (German)'), 'https://www.ey.com/de_de/newsroom/2026/03/ey-analyse-dax40-gesamtjahr-2025'),
    ];
  }
}
