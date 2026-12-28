/// Pensions and generations: young and old, and two views of what that means.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'charts.dart';
import 'data.dart';
import 'texts.dart';
import 'ui.dart';

enum _View { ages, debate }

class PensionPage extends StatefulWidget {
  const PensionPage(this.data, {super.key});

  final Generations data;

  @override
  State<PensionPage> createState() => _PensionPageState();
}

class _PensionPageState extends State<PensionPage> {
  _View _view = _View.ages;
  int _limit = 65;

  Generations get _data => widget.data;
  String get _end => _data.peopleYears.last;

  double _total(int limit, String year) => _data.people(_data.ages[limit]!.total, year);

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t('Rente und Generationen', 'Pensions and generations'))),
      body: ListView(
        key: PageStorageKey('pension${_view.name}'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          Choice<_View>(
            selected: _view,
            options: {_View.ages: t('Jung und Alt', 'Young and old'), _View.debate: t('Zwei Sichten', 'Two views')},
            onChanged: (v) => setState(() => _view = v),
          ),
          const SizedBox(height: 12),
          ...switch (_view) {
            _View.ages => _ages(t),
            _View.debate => _debate(t),
          },
        ],
      ),
    );
  }

  Widget _chips<T>(Map<T, String> options, T selected, ValueChanged<T> change) => Wrap(
    spacing: 8,
    children: [for (final MapEntry(:key, :value) in options.entries) ChoiceChip(label: Text(value), selected: key == selected, onSelected: (_) => setState(() => change(key)))],
  );

  // ---------------------------------------------------------------- young and old

  List<Widget> _ages(Texts t) {
    final group = _data.ages[_limit]!;
    String n(String year) => t.number(_total(_limit, year));
    return [
      Text(
        t('Auf 100 Menschen zwischen 20 und ${_limit - 1} Jahren kommen so viele unter 20 und so viele ab $_limit Jahren.', 'For every 100 people aged 20 to ${_limit - 1} there are this many under 20 and this many aged $_limit and over.'),
        style: mutedText,
      ),
      const SizedBox(height: 6),
      _chips({65: t('Rente ab 65', 'Pension at 65'), 67: t('Rente ab 67', 'Pension at 67')}, _limit, (v) => _limit = v),
      const SizedBox(height: 8),
      Panel(
        child: TrendChart(
          fromZero: true,
          events: const [], // they did not change the age groups
          periods: _data.peopleYears,
          lastKnown: _data.lastKnown,
          projection: t('Vorausberechnung', 'Projection'),
          series: [
            ChartSeries(t('Zusammen', 'Together'), Palette.series[0], group.total),
            ChartSeries(t('Ältere', 'Older people'), Palette.series[1], group.old),
            ChartSeries(t('Kinder und Jugendliche', 'Children and teenagers'), Palette.series[2], group.young),
          ],
          format: (v) => t.number(v, 1),
          axisFormat: t.number,
          periodName: (p) => p,
          label: t('Liniendiagramm: Kinder und Ältere je 100 Menschen im Erwerbsalter', 'Line chart: children and older people per 100 people of working age'),
        ),
      ),
      Explain(
        t('1970 kamen auf 100 Menschen im Erwerbsalter ${n('1970')} Jüngere und Ältere, ${_data.lastKnown} waren es ${n(_data.lastKnown)}, $_end werden es voraussichtlich ${n(_end)} sein. Früher waren die meisten davon Kinder, künftig sind die meisten Ältere.',
            'In 1970 there were ${n('1970')} younger and older people for every 100 of working age, in ${_data.lastKnown} there were ${n(_data.lastKnown)}, and in $_end there will probably be ${n(_end)}. In the past most of them were children, in future most will be older people.'),
      ),
      Details([
        (
          t('Erwerbsalter', 'Working age'),
          t('Alle von 20 bis 64 Jahren, mit der Altersgrenze 67 von 20 bis 66. Nicht alle davon arbeiten, und manche Ältere arbeiten weiter. Das Bild zeigt also das Alter, nicht die Beschäftigung.',
              'Everyone aged 20 to 64, or 20 to 66 with the age limit of 67. Not all of them work, and some older people keep working. So the chart shows age, not employment.'),
        ),
        (
          t('Rente ab 67', 'Pension at 67'),
          t('Die Altersgrenze steigt schrittweise und liegt erst für Menschen ab dem Geburtsjahrgang 1964 bei 67 Jahren.', 'The age limit rises step by step and only reaches 67 for people born in 1964 or later.'),
        ),
        (
          t('Vorausberechnung', 'Projection'),
          t('Mittlere Annahmen des Statistischen Bundesamts zu Geburten, Lebenserwartung und Zuwanderung. Je nach Annahme liegt die Summe $_end zwischen ${t.number(group.low)} und ${t.number(group.high)}.',
              'Moderate assumptions of the Federal Statistical Office about births, life expectancy and immigration. Depending on the assumptions the total in $_end is between ${t.number(group.low)} and ${t.number(group.high)}.'),
        ),
        (
          t('Kinder und Ältere kosten nicht dasselbe', 'Children and older people do not cost the same'),
          t('Kinder werden vor allem von ihren Eltern und über Kitas und Schulen versorgt, Ältere vor allem über Beiträge zur Renten-, Kranken- und Pflegeversicherung. Fallen Kosten an einer Stelle weg, fließt das Geld nicht von selbst an die andere.',
              'Children are mainly provided for by their parents and through nurseries and schools, older people mainly through contributions to pension, health and care insurance. If costs fall in one place, the money does not flow to the other by itself.'),
        ),
        (
          t('Quellen', 'Sources'),
          t('Eurostat und Statistisches Bundesamt, 16. koordinierte Bevölkerungsvorausberechnung. Die Zahlen vor 1990 gelten für West- und Ostdeutschland zusammen.',
              'Eurostat and Federal Statistical Office, 16th coordinated population projection. Figures before 1990 cover western and eastern Germany together.'),
        ),
      ]),
    ];
  }

  // ---------------------------------------------------------------- two views

  Widget _side(Texts t, String title, String who, List<String> points) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: titleText),
        const SizedBox(height: 2),
        Text(who, style: mutedText.copyWith(fontSize: 13)),
        for (final p in points)
          Padding(
            padding: const EdgeInsets.only(top: 9),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(padding: EdgeInsets.only(top: 8, right: 10), child: CircleAvatar(radius: 2.5, backgroundColor: Palette.muted)),
                Expanded(child: Text(p, style: const TextStyle(fontSize: 14.5, height: 1.45))),
              ],
            ),
          ),
      ],
    ),
  );

  List<Widget> _debate(Texts t) {
    final d = _data;
    String n(int limit, String year) => t.number(_total(limit, year));
    final old = d.ages[67]!.old;
    final low = d.years[d.labourShare.indexOf(d.labourShare.reduce(math.min))];
    return [
      Text(t('Fachleute lesen dieselben Zahlen verschieden. Beide Seiten in Kürze, in unseren Worten.', 'Experts read the same figures differently. Both sides in short, in our words.'), style: mutedText),
      const SizedBox(height: 12),
      _side(t, t('Es liegt an der Verteilung', 'It is about distribution'), t('Maurice Höfgen und Michael Paetz, Ökonomen, November 2025', 'Maurice Höfgen and Michael Paetz, economists, November 2025'), [
        t('Es gibt mehr Ältere, aber weniger Kinder. Mit der Rente ab 67 sei die Last 2070 etwa so hoch wie 1970.', 'There are more older people but fewer children. With pensions at 67, they say, the burden in 2070 is about as high as in 1970.'),
        t('Mehr Geburten helfen erst einmal nicht, denn auch Kinder müssen versorgt werden. Eher helfe Zuwanderung.', 'More births do not help at first, because children need to be provided for too. Immigration would help more.'),
        t('Die Wirtschaft sei stark gewachsen, Löhne und Renten hätten nicht Schritt gehalten.', 'The economy has grown strongly, but wages and pensions have not kept up.'),
        t('Vorschläge: höhere Beiträge auf hohe Einkommen bei gedeckelter Rente, mehr Steuern auf Gewinne und Vermögen, ein höheres Rentenniveau.', 'Proposals: higher contributions on high incomes with a capped pension, more taxes on profits and wealth, a higher pension level.'),
      ]),
      _side(t, t('Es liegt an der Alterung', 'It is about ageing'), t('Sachverständigenrat für Wirtschaft, Jahresgutachten 2023/24', 'German Council of Economic Experts, annual report 2023/24'), [
        t('Wenn die Babyboomer in Rente gehen, altert die Bevölkerung besonders schnell.', 'When the baby boomers retire, the population ages particularly fast.'),
        t('Ohne Reform drohten ein sinkendes Rentenniveau und stark steigende Beiträge.', 'Without reform, a falling pension level and sharply rising contributions are likely.'),
        t('Mehr Zuwanderung und mehr Erwerbstätige entlasteten nur vorübergehend.', 'More immigration and more people at work would only help for a while.'),
        t('Vorschläge: das Rentenalter an die Lebenserwartung koppeln, zusätzlich am Kapitalmarkt vorsorgen und Renten langsamer erhöhen, mit Ausgleich für kleine Renten. Einzelne Mitglieder des Rats sahen das anders.',
            'Proposals: link the pension age to life expectancy, save additionally on the capital market and raise pensions more slowly, with compensation for small pensions. Some members of the council disagreed.'),
      ]),
      const SizedBox(height: 4),
      Heading(t('Was die Zahlen dazu sagen', 'What the figures say')),
      const SizedBox(height: 10),
      Points([
        (
          t('Jung und Alt zusammen', 'Young and old together'),
          t('Bei Rente ab 67 kommen $_end auf 100 Menschen im Erwerbsalter ${n(67, _end)} Jüngere und Ältere. 1970 waren es ${n(65, '1970')}, damals mit Rente ab 65. Das ist ähnlich viel. Mit gleicher Altersgrenze liegt $_end deutlich höher: ${n(65, _end)} statt ${n(65, '1970')}.',
              'With pensions at 67 there will be ${n(67, _end)} younger and older people for every 100 of working age in $_end. In 1970 there were ${n(65, '1970')}, then with pensions at 65. That is similar. With the same age limit $_end is clearly higher: ${n(65, _end)} instead of ${n(65, '1970')}.'),
        ),
        (
          t('Nur die Älteren', 'Older people only'),
          t('Ihre Zahl je 100 Menschen im Erwerbsalter steigt in jedem Fall: von ${t.number(d.people(old, d.lastKnown))} auf ${t.number(old.last)}, auch bei Rente ab 67. Für die Rentenkasse zählt vor allem diese Zahl.',
              'Their number per 100 people of working age rises in any case: from ${t.number(d.people(old, d.lastKnown))} to ${t.number(old.last)}, even with pensions at 67. For the pension fund this is the figure that matters most.'),
        ),
        (
          t('Renten und Löhne', 'Pensions and wages'),
          t('Die Standardrente stieg seit 1990 nur etwa so stark wie die Preise. Die Löhne stiegen stärker: nach Abzug der Inflation um ${t.percent((d.wage.last / d.at(d.wage, '1990') - 1) * 100, 0)}. Das liegt vor allem an Reformen, die den Anstieg der Beiträge begrenzen sollten.',
              'Since 1990 the standard pension has only risen about as much as prices. Wages rose more: by ${t.percent((d.wage.last / d.at(d.wage, '1990') - 1) * 100, 0)} after inflation. The main reason is reforms meant to limit the rise in contributions.'),
        ),
        (
          t('Anteil der Beschäftigten', 'Share of labour'),
          t('Ihr Anteil an der Wirtschaftsleistung ist niedriger als 1970 (${t.number(d.labourShare.last)} statt ${t.percent(d.labourShare.first, 0)}), aber höher als $low.', 'Their share of output is lower than in 1970 (${t.number(d.labourShare.last)} instead of ${t.percent(d.labourShare.first, 0)}), but higher than in $low.'),
        ),
      ]),
      LinkButton(t('Beitrag von Höfgen und Paetz', 'Article by Höfgen and Paetz (German)'), 'https://www.geldfuerdiewelt.de/p/zu-viele-rentner-zu-wenig-kinder'),
      LinkButton(t('Gutachten des Sachverständigenrats', 'Report of the Council (German)'), 'https://www.sachverstaendigenrat-wirtschaft.de/fileadmin/dateiablage/gutachten/jg202324/JG202324_Kapitel_5.pdf'),
    ];
  }
}
