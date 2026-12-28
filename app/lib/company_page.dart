/// What companies spend: costs, dividends and board pay, and share prices next to profits.
library;

import 'package:material_ui/material_ui.dart';

import 'charts.dart';
import 'data.dart';
import 'texts.dart';
import 'ui.dart';

enum _View { costs, dividends, board, shares }

class CompanyPage extends StatefulWidget {
  const CompanyPage(this.data, {super.key});

  final Companies data;

  @override
  State<CompanyPage> createState() => _CompanyPageState();
}

class _CompanyPageState extends State<CompanyPage> {
  _View _view = _View.costs;
  bool _inEuros = false;

  Companies get _data => widget.data;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t('Unternehmen', 'Companies'))),
      body: ListView(
        key: PageStorageKey('company${_view.name}'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          Choice<_View>(
            selected: _view,
            options: {_View.costs: t('Kosten', 'Costs'), _View.dividends: t('Dividenden', 'Dividends'), _View.board: t('Vorstände', 'Boards'), _View.shares: 'DAX'},
            onChanged: (v) => setState(() => _view = v),
          ),
          const SizedBox(height: 12),
          ...switch (_view) {
            _View.costs => _costs(t),
            _View.dividends => _dividends(t),
            _View.board => _board(t),
            _View.shares => _shares(t),
          },
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- costs

  List<Widget> _costs(Texts t) {
    final d = _data;
    final (first, last) = (d.costYears.first, d.costYears.last);
    final [wages, wear, surplus, interest, taxes] = [for (final key in ['wages', 'wear', 'surplus', 'interest', 'taxes']) d.ofTurnover(key)];
    final purchases = 100 - wages - wear - surplus; // the rest, with taxes on production less subsidies
    final left = surplus - interest - taxes;
    String euro(double v) => t.german ? '${t.number(v, v < 3 ? 1 : 0)}\u00a0€' : '€${t.number(v, v < 3 ? 1 : 0)}';
    String now(String key) => t.signedPercent(d.grown(key).last, 0);
    String grew(String key) => t.percent(d.grown(key).last, 0);
    String paid(String key) => t.euroBillions(d.costs[key]!.last);
    final material = t('Material, Energie und Dienste', 'Materials, energy and services');
    final lines = [
      ('purchases', material, Palette.series[3]),
      ('wages', t('Löhne', 'Wages'), Palette.series[0]),
      ('wear', t('Verschleiß', 'Wear'), Palette.series[2]),
      ('interest', t('Zinsen', 'Interest'), Palette.series[4]),
      ('taxes', t('Steuern', 'Taxes'), Palette.series[5]),
      ('payouts', t('An Eigentümer', 'To owners'), Palette.series[1]),
    ];
    return [
      Heading(t('Wohin gehen 100 € Umsatz?', 'Where does €100 of turnover go?')),
      const SizedBox(height: 4),
      Text(t('Alle Unternehmen in Deutschland zusammen, ohne Banken und Versicherungen', 'All companies in Germany together, without banks and insurers'), style: mutedText),
      const SizedBox(height: 12),
      Panel(
        child: SplitBars(
          groups: [
            (material, const Color(0xFF3D4557)),
            (t('Löhne', 'Wages'), Palette.series[0]),
            (t('Verschleiß', 'Wear'), const Color(0xFF5F6A80)),
            (t('Zinsen', 'Interest'), Palette.series[4]),
            (t('Steuern', 'Taxes'), Palette.series[5]),
            (t('Bleibt übrig', 'Left over'), Palette.series[1]),
          ],
          rows: [(t('100\u00a0€ Umsatz, $last', '€100 of turnover, $last'), [purchases, wages, wear, interest, taxes, left])],
          named: const [1, 4, 5],
          format: (v) => t.percent(v, v < 10 ? 1 : 0),
        ),
      ),
      Explain(
        t('Von 100\u00a0€ Umsatz gingen $last ${euro(purchases)} an Lieferanten, ${euro(wages)} an die Beschäftigten und ${euro(wear)} in den Ersatz von Maschinen und Gebäuden. Zinsen kosteten ${euro(interest)}, Steuern auf den Gewinn ${euro(taxes)}. Am Ende blieben rund ${euro(left)} übrig.',
            'Of every €100 of turnover in $last, ${euro(purchases)} went to suppliers, ${euro(wages)} to employees and ${euro(wear)} into replacing machines and buildings. Interest cost ${euro(interest)}, taxes on profits ${euro(taxes)}. About ${euro(left)} was left in the end.'),
      ),
      Heading(t('Wie sich die Kosten entwickelt haben', 'How costs have changed')),
      const SizedBox(height: 4),
      Text(
        _inEuros ? t('Milliarden Euro im Jahr, in Preisen von ${d.priceYear}', 'Billions of euros a year, at ${d.priceYear} prices') : t('Veränderung seit $first in Prozent, nach Abzug der Inflation', 'Change since $first in percent, after inflation'),
        style: mutedText,
      ),
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        children: [
          for (final euros in [false, true])
            ChoiceChip(label: Text(euros ? t('In Euro', 'In euros') : t('Veränderung', 'Change')), selected: euros == _inEuros, onSelected: (_) => setState(() => _inEuros = euros)),
        ],
      ),
      const SizedBox(height: 8),
      Panel(
        child: TrendChart(
          fromZero: _inEuros,
          periods: d.costYears,
          series: [for (final (key, name, color) in lines) ChartSeries(name, color, _inEuros ? d.costs[key]! : d.grown(key))],
          format: _inEuros ? t.euroBillions : t.change,
          axisFormat: _inEuros ? t.number : t.change,
          periodName: (y) => y,
          label: t('Liniendiagramm: Kosten und Ausschüttungen der Unternehmen seit $first', 'Line chart: costs and payouts of companies since $first'),
        ),
      ),
      Explain(
        _inEuros
            ? t('$last zahlten die Unternehmen ${paid('purchases')} für Material, Energie und Dienste und ${paid('wages')} für Löhne. Der Verschleiß kostete ${paid('wear')}, Steuern auf Gewinne ${paid('taxes')}, Zinsen ${paid('interest')}. An die Eigentümer gingen ${paid('payouts')}. Das sind keine Kosten: Dieses Geld kommt aus dem Gewinn.',
                'In $last companies paid ${paid('purchases')} for materials, energy and services and ${paid('wages')} in wages. Wear cost ${paid('wear')}, taxes on profits ${paid('taxes')}, interest ${paid('interest')}. The owners received ${paid('payouts')}. These are not costs: this money comes out of the profit.')
            : t('Seit $first nach Abzug der Inflation: Material, Energie und Dienste ${now('purchases')}, Löhne ${now('wages')}, Verschleiß ${now('wear')}, Steuern auf Gewinne ${now('taxes')}, Zinsen ${now('interest')}. Der Umsatz wuchs um ${grew('turnover')}. Die Ausschüttungen an die Eigentümer stiegen um ${grew('payouts')}. Sie sind keine Kosten, sondern kommen aus dem Gewinn.',
                'Since $first, after inflation: materials, energy and services ${now('purchases')}, wages ${now('wages')}, wear ${now('wear')}, taxes on profits ${now('taxes')}, interest ${now('interest')}. Turnover grew by ${grew('turnover')}. Payouts to the owners rose by ${grew('payouts')}. They are not costs but come out of the profit.'),
      ),
      Details([
        (
          t('Umsatz', 'Turnover'),
          t('Wert aller Waren und Dienste, die Kapitalgesellschaften in Deutschland verkaufen. Bei Händlern zählt nur die Spanne zwischen Einkauf und Verkauf.', 'Value of all goods and services that corporations in Germany sell. For traders only the margin between buying and selling counts.'),
        ),
        (material, t('Alles, was die Unternehmen von anderen kaufen, und Steuern auf die Produktion abzüglich der Subventionen.', 'Everything companies buy from others, and taxes on production less subsidies.')),
        (t('Löhne', 'Wages'), t('Einschließlich der Sozialbeiträge der Arbeitgeber. Auch die Gehälter von Managern stecken hier drin.', 'Including the social contributions of employers. The pay of managers is part of this too.')),
        (
          t('Bleibt übrig', 'Left over'),
          t('Davon werden Ausschüttungen und neue Investitionen bezahlt. Dazu kommen Zinsen und Gewinne von Töchtern, auch aus dem Ausland. Deshalb können Unternehmen mehr ausschütten, als hier übrig bleibt.',
              'This pays for payouts and new investment. Interest and profits of subsidiaries, also from abroad, are added. That is why companies can pay out more than is left over here.'),
        ),
        (
          t('An Eigentümer', 'To owners'),
          t('Dividenden der Aktiengesellschaften, Gewinne, die eine GmbH an ihre Gesellschafter auszahlt, und Entnahmen bei Personengesellschaften. Ein Teil geht an andere Unternehmen, denen die Firma gehört.',
              'Dividends of stock corporations, profits a limited company pays to its shareholders, and withdrawals from partnerships. Part of it goes to other companies that own the firm.'),
        ),
        (t('Warum erst ab $first', 'Why only from $first'), t('Für die Jahre davor gibt es keine amtlichen Zahlen nur für Unternehmen. Quelle: Eurostat.', 'For earlier years there are no official figures for companies alone. Source: Eurostat.')),
      ]),
    ];
  }

  // ---------------------------------------------------------------- dividends

  List<Widget> _dividends(Texts t) {
    final d = _data;
    final (first, last) = (d.dividendYears.first, d.dividendYears.last);
    final times = t.number(d.dividends.last / d.dividends.first, 1);
    return [
      Heading(t('Dividenden der DAX-Konzerne', 'Dividends of the DAX companies')),
      const SizedBox(height: 4),
      Text(t('Milliarden Euro im Jahr, in Preisen von ${d.priceYear}', 'Billions of euros a year, at ${d.priceYear} prices'), style: mutedText),
      const SizedBox(height: 12),
      Panel(
        child: TrendChart(
          columns: true,
          periods: d.dividendYears,
          series: [ChartSeries(t('Dividenden', 'Dividends'), Palette.series[1], d.dividends)],
          format: t.euroBillions,
          axisFormat: t.number,
          periodName: (y) => y,
          label: t('Säulendiagramm: Dividenden der DAX-Konzerne je Jahr', 'Column chart: dividends of the DAX companies per year'),
        ),
      ),
      Explain(
        t('$last zahlten die DAX-Konzerne ${t.euroBillions(d.dividends.last)} an ihre Aktionäre, nach Abzug der Inflation das $times-Fache von $first. Für ${d.latestDividendYear} sind es ${t.euroBillions(d.latestDividend)}. Ein Teil des Sprungs 2022 kommt daher, dass der DAX seitdem 40 statt 30 Konzerne umfasst.',
            'In $last the DAX companies paid ${t.euroBillions(d.dividends.last)} to their shareholders, $times times as much as in $first after inflation. For ${d.latestDividendYear} it is ${t.euroBillions(d.latestDividend)}. Part of the jump in 2022 is because the DAX has had 40 instead of 30 companies since then.'),
      ),
      Details([
        (t('Dividenden', 'Dividends'), t('Alles, was die Konzerne im DAX im jeweiligen Jahr an ihre Aktionäre zahlen, ohne Sonderdividenden.', 'Everything the companies in the DAX pay to their shareholders in that year, without special dividends.')),
        (
          t('Keine Kosten', 'Not a cost'),
          t('Dividenden werden aus dem Gewinn bezahlt, nachdem alle Kosten und Steuern abgezogen sind. Alle Ausschüttungen, auch die kleinerer Firmen, stehen unter „Kosten“.', 'Dividends are paid out of the profit after all costs and taxes. All payouts, also those of smaller firms, are under “Costs”.'),
        ),
        (t('Quelle', 'Source'), t('Dividendenstudie der FOM Hochschule und der Aktionärsvereinigung DSW, mit den Verbraucherpreisen umgerechnet.', 'Dividend study by FOM University and the shareholder association DSW, converted with consumer prices.')),
      ]),
      LinkButton(t('Dividendenstudie 2026', 'Dividend study 2026 (German)'), 'https://idw-online.de/en/news869031'),
    ];
  }

  // ---------------------------------------------------------------- board members

  List<Widget> _board(Texts t) {
    final d = _data;
    final (first, last) = (d.boardYears.first, d.boardYears.last);
    final (before, now) = (t.number(d.boardRatio.first!), t.number(d.boardRatio.last!));
    final all = d.pay * d.members / 1e9;
    final early = t.euro((d.firstPay / 1000).round() * 1000);
    final times = t.number((d.dividends.last / all / 10).floor() * 10);
    return [
      Heading(t('Was DAX-Vorstände verdienen', 'What DAX board members earn')),
      const SizedBox(height: 4),
      Text(t('Das Wievielfache eines Beschäftigten im selben Konzern. Für Jahre ohne Säule liegt uns keine Zahl vor.', 'As a multiple of an employee in the same company. For years without a column we have no figure.'), style: mutedText),
      const SizedBox(height: 12),
      Panel(
        child: TrendChart(
          columns: true,
          periods: d.boardYears,
          series: [ChartSeries(t('DAX-Vorstand', 'DAX board member'), Palette.series[0], d.boardRatio)],
          format: (v) => t('${t.number(v)}-fach', '${t.number(v)} times'),
          axisFormat: t.number,
          periodName: (y) => y,
          label: t('Säulendiagramm: Vergütung eines DAX-Vorstands als Vielfaches eines Beschäftigten', 'Column chart: pay of a DAX board member as a multiple of an employee'),
        ),
      ),
      Explain(
        t('$last verdiente ein DAX-Vorstand im Schnitt ${t.number(d.pay / 1e6, 1)} Millionen\u00a0€, das $now-Fache eines Beschäftigten. $first waren es rund $early und das $before-Fache. Nach Abzug der Inflation stieg die Vergütung damit um ${t.percent(d.payGrowth, 0)}, die Löhne in Deutschland stiegen um ${t.percent(d.wageGrowth, 0)}. Alle ${d.members} DAX-Vorstände zusammen kosten rund ${t.number(all)}\u00a0Milliarde\u00a0€ im Jahr. Die Dividenden der DAX-Konzerne sind gut $times-mal so hoch.',
            'In $last a DAX board member earned €${t.number(d.pay / 1e6, 1)} million on average, $now times as much as an employee. In $first it was about $early and $before times. So after inflation their pay rose by ${t.percent(d.payGrowth, 0)}, wages in Germany by ${t.percent(d.wageGrowth, 0)}. All ${d.members} DAX board members together cost about €${t.number(all)} billion a year. The dividends of the DAX companies are more than $times times as high.'),
      ),
      Details([
        (
          t('Vergütung', 'Pay'),
          t('Durchschnitt aller Vorstandsmitglieder, nicht nur der Chefs: festes Gehalt, Boni und Aktien. Verglichen wird mit den Personalkosten je Beschäftigten.', 'Average of all board members, not only the chairs: fixed salary, bonuses and shares. It is compared with staff costs per employee.'),
        ),
        (
          t('Der Rückgang 2022', 'The fall in 2022'),
          t('Er hat mehrere Gründe: Die Boni sanken, die Personalkosten stiegen, und der DAX hat seit Ende 2021 zehn Konzerne mehr.', 'It has several reasons: bonuses fell, staff costs rose, and the DAX has had ten more companies since the end of 2021.'),
        ),
        (t('Andere Manager', 'Other managers'), t('Für Geschäftsführer kleinerer Firmen gibt es keine vergleichbare lange Reihe.', 'For managing directors of smaller firms there is no comparable long series.')),
        (
          t('Quellen', 'Sources'),
          t('Bis 2010 Humboldt-Universität zu Berlin, ab 2012 DSW und Technische Universität München. Beide rechnen nicht ganz gleich. Zahl der Vorstände: Odgers.', 'Until 2010 Humboldt-Universität zu Berlin, from 2012 DSW and Technical University of Munich. Their methods differ slightly. Number of board members: Odgers.'),
        ),
      ]),
      LinkButton(t('Studie von DSW und TU München', 'Study by DSW and TU Munich (German)'), 'https://www.dsw-info.de/presse/detail/dsw-vorstandsverguetungsstudie-2026'),
    ];
  }

  // ---------------------------------------------------------------- share prices

  List<Widget> _shares(Texts t) {
    final d = _data;
    List<double> grown(List<double> values) => [for (final v in values) v - 100];
    String now(List<double> values) => t.signedPercent(values.last - 100, 0);
    return [
      Heading(t('Warum steigt der DAX viel stärker als die Gewinne?', 'Why does the DAX rise far more than profits?')),
      const SizedBox(height: 4),
      Text(t('Veränderung seit 1970 in Prozent, nach Abzug der Inflation. Aktienkurse ohne Dividenden.', 'Change since 1970 in percent, after inflation. Share prices without dividends.'), style: mutedText),
      const SizedBox(height: 12),
      Panel(
        child: TrendChart(
          events: ChartEvent.values,
          periods: d.shareYears,
          series: [ChartSeries(t('Aktienkurse', 'Share prices'), Palette.series[0], grown(d.shares)), ChartSeries(t('Gewinne', 'Profits'), Palette.series[1], grown(d.profits))],
          format: t.change,
          axisFormat: t.change,
          periodName: (p) => p,
          label: t('Liniendiagramm: Veränderung deutscher Aktienkurse und Gewinne seit 1970', 'Line chart: change in German share prices and profits since 1970'),
        ),
      ),
      Explain(
        t('Von ${d.shareYears.first} bis ${d.shareYears.last} nach Abzug der Inflation: Aktienkurse ${now(d.shares)}, Gewinne ${now(d.profits)}. Aktien schwanken stark: Mal lagen sie unter den Gewinnen, wie um 1980, mal weit darüber, wie im Jahr 2000. Der DAX selbst steigt noch viel stärker.',
            'From ${d.shareYears.first} to ${d.shareYears.last}, after inflation: share prices ${now(d.shares)}, profits ${now(d.profits)}. Shares vary a lot: at times they were below profits, as around 1980, at times far above, as in 2000. The DAX itself rises even more.'),
      ),
      Heading(t('Vier Gründe', 'Four reasons')),
      const SizedBox(height: 10),
      Points([
        (
          t('Der DAX zählt Dividenden mit', 'The DAX includes dividends'),
          t('Er tut so, als würden alle Ausschüttungen sofort wieder angelegt. Er begann Ende 1987 bei 1.000 Punkten und stand Ende 2025 bei rund 24.500. Die Kurse selbst stiegen viel weniger.', 'It assumes that every dividend is reinvested at once. It started at 1,000 points at the end of 1987 and stood at about 24,500 at the end of 2025. The prices themselves rose far less.'),
        ),
        (t('Die Inflation steckt noch im DAX', 'The DAX still contains inflation'), t('Im Bild ist sie herausgerechnet.', 'In the chart it is taken out.')),
        (
          t('Der DAX, das sind nur 40 Konzerne', 'The DAX is only 40 large companies'),
          t('Sie verdienen vor allem im Ausland, und dort sind die Gewinne viel stärker gestiegen als hier. Das Bild zählt die Gewinne der ganzen Wirtschaft.', 'They earn mostly abroad, where profits have risen far more than here. The chart counts the profits of the whole economy.'),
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
          t('Gewinne, Zinsen und Mieten der ganzen Wirtschaft nach allen Kosten und Abschreibungen, dazu Einkünfte aus dem Ausland, abzüglich der Zahlungen dorthin. Für 1970 gibt es keine Zahlen nur für Unternehmen. Was Selbstständige für ihre eigene Arbeit bekommen, ist abgezogen. Quellen: Eurostat, Europäische Kommission (AMECO).',
              'Profits, interest and rents of the whole economy after all costs and depreciation, plus income from abroad less payments abroad. For 1970 there are no figures for companies alone. What the self-employed earn for their own work is deducted. Sources: Eurostat, European Commission (AMECO).'),
        ),
        (t('West und Ost', 'West and east'), t('Gewinne bis 1991 für Westdeutschland, danach für ganz Deutschland, ohne Sprung verbunden.', 'Profits for western Germany until 1991, then for all of Germany, joined without a jump.')),
      ]),
      LinkButton(t('Auswertung von EY', 'Analysis by EY (German)'), 'https://www.ey.com/de_de/newsroom/2026/03/ey-analyse-dax40-gesamtjahr-2025'),
    ];
  }
}
