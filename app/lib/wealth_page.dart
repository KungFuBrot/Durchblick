/// Rich and poor: the richest 1 % and the poorer half, and the largest companies next to all others.
library;

import 'package:material_ui/material_ui.dart';

import 'charts.dart';
import 'data.dart';
import 'texts.dart';
import 'ui.dart';

class WealthPage extends StatefulWidget {
  const WealthPage(this.data, this.profits, {super.key});

  final Inequality data;
  final SizeProfits profits;

  @override
  State<WealthPage> createState() => _WealthPageState();
}

class _WealthPageState extends State<WealthPage> {
  // Both ends in colour, everything between in grey: the comparison is about the ends.
  static final _colors = [Palette.series[0], const Color(0xFF3D4557), const Color(0xFF5F6A80), Palette.series[1]];

  bool _people = true;
  bool _wealth = true;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t('Arm und Reich', 'Rich and poor'))),
      body: ListView(
        key: PageStorageKey('wealth$_people'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          Choice<bool>(selected: _people, options: {true: t('Menschen', 'People'), false: t('Unternehmen', 'Companies')}, onChanged: (v) => setState(() => _people = v)),
          const SizedBox(height: 12),
          if (_people) ..._peopleView(t) else ...[..._firms(t), const SizedBox(height: 8), ..._sizes(t)],
        ],
      ),
    );
  }

  /// One digit after the point only where it matters.
  String _percent(Texts t, double v) => t.percent(v, v < 10 && v != v.roundToDouble() ? 1 : 0);

  // ---------------------------------------------------------------- people

  List<Widget> _peopleView(Texts t) {
    final d = widget.data;
    final (owned, earned) = (d.wealth.latest, d.income.latest);
    String p(double v) => _percent(t, v);
    String money(double v) => v >= 1e6 ? t('${t.number(v / 1e6, 1)} Millionen\u00a0€', '€${t.number(v / 1e6, 1)} million') : t.euro(v);
    final shown = _wealth ? d.wealth : d.income;
    final what = _wealth ? t('Vermögen', 'wealth') : t('Einkommen', 'income');
    final (rich, poor) = (t('Reichstes 1\u00a0%', 'Richest 1%'), t('Ärmere Hälfte', 'Poorer half'));
    return [
      Heading(t('Das reichste Prozent und die ärmere Hälfte', 'The richest one percent and the poorer half')),
      const SizedBox(height: 4),
      Text(t('Alle Erwachsenen in Deutschland, ${d.wealth.years.last}. Jeder Balken ist 100\u00a0%.', 'All adults in Germany, ${d.wealth.years.last}. Each bar is 100%.'), style: mutedText),
      const SizedBox(height: 12),
      Panel(
        child: SplitBars(
          groups: [(poor, _colors[0]), (t('Nächste 40\u00a0%', 'Next 40%'), _colors[1]), (t('Nächste 9\u00a0%', 'Next 9%'), _colors[2]), (rich, _colors[3])],
          rows: [
            (t('So viele Menschen sind es', 'How many people they are'), const [50, 40, 9, 1]),
            (t('So viel Einkommen haben sie', 'How much income they have'), earned.all),
            (t('So viel Vermögen haben sie', 'How much wealth they have'), owned.all),
          ],
          format: p,
        ),
      ),
      Explain(
        t('Das reichste 1\u00a0% besitzt ${p(owned.top)} des Vermögens, die ärmere Hälfte zusammen ${p(owned.half)}. Beim Einkommen ist der Abstand kleiner: ${p(earned.top)} zu ${p(earned.half)}. In Euro: Ein Haushalt der ärmeren Hälfte besitzt im Schnitt rund ${money(d.poorHousehold)}, einer der reichsten 10\u00a0% rund ${money(d.richHousehold)}. Genau in der Mitte liegt ein Haushalt mit rund ${money(d.medianHousehold)}.',
            'The richest 1% own ${p(owned.top)} of all wealth, the poorer half together ${p(owned.half)}. For income the gap is smaller: ${p(earned.top)} compared with ${p(earned.half)}. In euros: a household in the poorer half owns about ${money(d.poorHousehold)} on average, one in the richest 10% about ${money(d.richHousehold)}. Exactly in the middle is a household with about ${money(d.medianHousehold)}.'),
      ),
      Heading(t('Wie sich das verändert hat', 'How this has changed')),
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        children: [
          for (final wealth in [true, false])
            ChoiceChip(label: Text(wealth ? t('Vermögen', 'Wealth') : t('Einkommen', 'Income')), selected: wealth == _wealth, onSelected: (_) => setState(() => _wealth = wealth)),
        ],
      ),
      const SizedBox(height: 8),
      Panel(
        child: TrendChart(
          fromZero: true,
          periods: shown.years,
          series: [ChartSeries(rich, _colors[3], shown.top), ChartSeries(poor, _colors[0], shown.half)],
          format: t.percent,
          axisFormat: t.percent,
          periodName: (y) => y,
          label: t('Liniendiagramm: Anteil des reichsten Prozents und der ärmeren Hälfte am $what', 'Line chart: share of the richest one percent and the poorer half in $what'),
        ),
      ),
      Explain(
        t('Von ${shown.years.first} bis ${shown.years.last} stieg der Anteil des reichsten 1\u00a0% am $what von ${p(shown.top.first)} auf ${p(shown.top.last)}. Der Anteil der ärmeren Hälfte sank von ${p(shown.half.first)} auf ${p(shown.half.last)}. Seit 2015 hat sich wenig verändert.',
            'From ${shown.years.first} to ${shown.years.last} the share of the richest 1% in $what rose from ${p(shown.top.first)} to ${p(shown.top.last)}. The share of the poorer half fell from ${p(shown.half.first)} to ${p(shown.half.last)}. Since 2015 little has changed.'),
      ),
      Details([
        (
          t('Vermögen', 'Wealth'),
          t('Häuser, Geld, Aktien und Firmen, abzüglich der Schulden. Ansprüche auf Rente zählen nicht mit. Rechnet man sie dazu, steigt der Anteil der ärmeren Hälfte nach einer Studie des DIW von 2 auf 9\u00a0%, und der des reichsten Prozents sinkt von 30 auf 20\u00a0%.',
              'Homes, money, shares and businesses, less debts. Pension rights are not included. If they are added, the share of the poorer half rises from 2% to 9% according to a study by DIW Berlin, and that of the richest one percent falls from 30% to 20%.'),
        ),
        (
          t('Einkommen', 'Income'),
          t('Löhne, Renten, Gewinne, Zinsen und Mieten eines Jahres nach Steuern, mit Geldleistungen des Staates. Auch Gewinne, die in den Firmen bleiben, zählen bei den Eigentümern mit.',
              'Wages, pensions, profits, interest and rents of one year after taxes, including cash benefits. Profits that stay in companies count as income of the owners.'),
        ),
        (
          t('Wer verglichen wird', 'Who is compared'),
          t('Alle Erwachsenen ab 20 Jahren. Paare teilen sich ihr Vermögen und Einkommen je zur Hälfte. Beim Vermögen sind sie nach Vermögen geordnet, beim Einkommen nach Einkommen. Es sind also nicht immer dieselben Menschen.',
              'All adults from the age of 20. Couples share their wealth and income equally. For wealth people are ranked by wealth, for income by income. So they are not always the same people.'),
        ),
        (
          t('Wie sicher das ist', 'How certain this is'),
          t('Sehr große Vermögen werden nirgends amtlich erfasst, deshalb sind es Schätzungen. Beim Vermögen kommt die Europäische Zentralbank für das ${t.quarterName(d.quarter)} auf ähnliche Werte: ${p(d.bottom50)} für die ärmere Hälfte und ${p(d.top10)} für die reichsten 10\u00a0% (hier ${p(owned.next! + owned.top)}). Das DIW schätzte das reichste Prozent für 2017 höher, auf 35\u00a0%. Beim Einkommen zeigt die Haushaltsbefragung der EU ${d.surveyYear} kleinere Unterschiede: ${p(d.surveyHalf)} für die ärmere Hälfte und ${p(d.surveyTop)} für das reichste Prozent. Sie erfasst sehr hohe Einkommen schlecht und lässt Gewinne weg, die in den Firmen bleiben.',
              'Very large fortunes are not officially recorded anywhere, so these are estimates. For wealth, the European Central Bank arrives at similar figures for ${t.quarterName(d.quarter)}: ${p(d.bottom50)} for the poorer half and ${p(d.top10)} for the richest 10% (here ${p(owned.next! + owned.top)}). DIW Berlin put the richest one percent higher for 2017, at 35%. For income, the household survey of the EU shows smaller differences in ${d.surveyYear}: ${p(d.surveyHalf)} for the poorer half and ${p(d.surveyTop)} for the richest one percent. It records very high incomes poorly and leaves out profits that stay in companies.'),
        ),
        (t('Quellen', 'Sources'), t('World Inequality Database, Europäische Zentralbank (Vermögen der Haushalte), Eurostat.', 'World Inequality Database, European Central Bank (wealth of households), Eurostat.')),
      ]),
      LinkButton(t('Studie des DIW zu Rentenansprüchen', 'Study by DIW on pension rights (German)'), 'https://www.diw.de/de/diw_01.c.884879.de/rentenansprueche_haben_grosse_bedeutung_fuer_vermoegenssituation_aermerer_haushalte.html'),
      const LinkButton('World Inequality Database', 'https://wid.world/country/germany/'),
    ];
  }

  // ---------------------------------------------------------------- companies

  List<Widget> _firms(Texts t) {
    final d = widget.data;
    String p(double v) => _percent(t, v);
    return [
      Heading(t('Die größten Unternehmen und alle anderen', 'The largest companies and all others')),
      const SizedBox(height: 4),
      Text(t('Unternehmen mit Gewinn, ${d.firmYear}. Jeder Balken ist 100\u00a0%.', 'Companies with a profit, ${d.firmYear}. Each bar is 100%.'), style: mutedText),
      const SizedBox(height: 12),
      Panel(
        child: SplitBars(
          groups: [(t('Gewinn unter 15.000\u00a0€', 'Profit below €15,000'), _colors[0]), (t('Dazwischen', 'In between'), _colors[1]), (t('Gewinn ab 5 Millionen\u00a0€', 'Profit from €5 million'), _colors[3])],
          rows: [(t('So viele Unternehmen sind es', 'How many companies they are'), d.firmShares.all), (t('So viel Gewinn machen sie', 'How much profit they make'), d.profitShares.all)],
          format: p,
        ),
      ),
      Explain(
        t('${t.number(d.largeFirms)} von ${t.number(d.firms)} Unternehmen machten ${d.firmYear} mindestens 5 Millionen Euro Gewinn, das sind ${p(d.firmShares.top)}. Auf sie entfielen ${p(d.profitShares.top)} aller Gewinne. ${p(d.firmShares.half)} der Unternehmen verdienten weniger als 15.000\u00a0€ und kamen zusammen auf ${p(d.profitShares.half)}. Unternehmen mit Verlust fehlen im Bild: Das waren ${p(d.noProfit)} aller Unternehmen. Große Unternehmen haben auch viel mehr Beschäftigte und Umsatz.',
            '${t.number(d.largeFirms)} of ${t.number(d.firms)} companies made a profit of at least 5 million euros in ${d.firmYear}, that is ${p(d.firmShares.top)}. They accounted for ${p(d.profitShares.top)} of all profits. ${p(d.firmShares.half)} of companies earned less than €15,000 and together accounted for ${p(d.profitShares.half)}. Companies with a loss are not in the chart: they were ${p(d.noProfit)} of all companies. Large companies also have far more employees and turnover.'),
      ),
      Details([
        (
          t('Unternehmen', 'Companies'),
          t('Kapitalgesellschaften wie GmbH und AG und andere Körperschaften laut Steuerstatistik. Konzerne, die eine gemeinsame Steuererklärung abgeben, zählen einmal. Einzelunternehmen und Personengesellschaften fehlen.',
              'Corporations and similar bodies according to tax statistics. Groups that file one joint tax return count once. Sole traders and partnerships are missing.'),
        ),
        (
          t('Gewinn', 'Profit'),
          t('Steuerliche Einkünfte vor Steuern, vor allem aus Deutschland. Gewinnanteile von Töchtern sind fast ganz steuerfrei und deshalb kaum enthalten.',
              'Taxable income before taxes, mostly from Germany. Dividends from subsidiaries are almost entirely tax-free and therefore hardly included.'),
        ),
        (
          t('Warum die Zahlen so alt sind', 'Why the figures are so old'),
          t('Steuerbescheide brauchen Jahre, die Statistik erscheint erst danach. 2020 entfielen 60\u00a0% der Gewinne auf Unternehmen ab 5 Millionen Euro Gewinn, 2019 waren es 62\u00a0%.',
              'Tax assessments take years, and the statistics only appear afterwards. In 2020 companies with a profit from 5 million euros accounted for 60% of profits, in 2019 for 62%.'),
        ),
        (
          t('Andere Messung', 'Another measure'),
          t('Die 100 größten Unternehmen erwirtschafteten 2022 zusammen 15\u00a0% der gesamten Wertschöpfung, so die Monopolkommission.', 'The 100 largest companies together produced 15% of total value added in 2022, according to the German Monopolies Commission.'),
        ),
        (t('Quelle', 'Source'), t('Statistisches Bundesamt, Körperschaftsteuerstatistik.', 'Federal Statistical Office, corporate income tax statistics.')),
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
          t('Jahresergebnis vor Gewinnsteuern aus den Bilanzen, hochgerechnet von der Deutschen Bundesbank. Banken, Versicherungen, Landwirtschaft und viele freie Berufe fehlen. Gewinne von Töchtern im Ausland zählen mit, sobald sie nach Deutschland ausgeschüttet werden. Die Zahlen stammen aus Bilanzen, die ganz oben aus Steuerbescheiden.',
              'Annual result before taxes on income from company accounts, extrapolated by the Deutsche Bundesbank. Banks, insurers, agriculture and many liberal professions are missing. Profits of subsidiaries abroad count once they are paid out to Germany. These figures come from company accounts, those at the top from tax returns.'),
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
