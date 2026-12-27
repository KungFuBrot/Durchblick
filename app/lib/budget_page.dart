/// The state budget: totals, what the money is for, where it comes from, what is built.
library;

import 'package:material_ui/material_ui.dart';

import 'budget_texts.dart';
import 'charts.dart';
import 'data.dart';
import 'texts.dart';
import 'ui.dart';

/// Three ways to compare years. Plain euros would only show inflation.
enum BudgetMetric {
  real,
  person,
  share;

  String label(Texts t) => switch (this) {
    real => t('Ohne Inflation', 'After inflation'),
    person => t('Je Einwohner', 'Per person'),
    share => t('In % vom BIP', 'As % of GDP'),
  };

  String note(Texts t, String year) => switch (this) {
    real => t('In Milliarden Euro und Preisen von $year. Die Inflation ist also herausgerechnet.', 'In billions of euros at $year prices, so inflation is taken out.'),
    person => t('Je Einwohner und Jahr, in Preisen von $year.', 'Per person and year, at $year prices.'),
    share => t('In Prozent der Wirtschaftsleistung des jeweiligen Jahres.', 'As a percentage of GDP in each year.'),
  };

  double of(Budget b, double v, int i) => switch (this) {
    real => v / b.deflator[i] * 100,
    person => v / b.deflator[i] * 100 * 1000 / b.people[i],
    share => v / b.gdp[i] * 100,
  };

  List<double?> all(Budget b, List<double?> values) => [for (final (i, v) in values.indexed) v == null ? null : of(b, v, i)];

  String text(double v, Texts t) => switch (this) {
    real => t.euroBillions(v),
    person => t.euro((v / 10).round() * 10),
    share => t.percent(v),
  };

  String axis(double v, int digits, Texts t) => this == share ? t.percent(v, digits) : t.number(v, digits);
}

enum _View { total, spending, revenue }

class BudgetPage extends StatefulWidget {
  const BudgetPage(this.budget, {super.key});

  final Budget budget;

  @override
  State<BudgetPage> createState() => _BudgetPageState();
}

class _BudgetPageState extends State<BudgetPage> {
  _View _view = _View.total;
  BudgetMetric _metric = BudgetMetric.real;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t('Staatshaushalt', 'State budget'))),
      body: ListView(
        key: PageStorageKey('budget${_view.name}'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          Choice<_View>(
            selected: _view,
            options: {_View.total: t('Überblick', 'Overview'), _View.spending: t('Ausgaben', 'Spending'), _View.revenue: t('Einnahmen', 'Revenue')},
            onChanged: (v) => setState(() => _view = v),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [for (final m in BudgetMetric.values) ChoiceChip(label: Text(m.label(t)), selected: _metric == m, onSelected: (_) => setState(() => _metric = m))],
          ),
          const SizedBox(height: 6),
          Text(_metric.note(t, widget.budget.years.last), style: mutedText),
          const SizedBox(height: 12),
          ...switch (_view) {
            _View.total => _total(t),
            _View.spending => _groups(t, widget.budget.spending, widget.budget.detailed, Palette.series[1], spendingTexts),
            _View.revenue => _groups(t, widget.budget.revenue, widget.budget.years.length - 1, Palette.series[0], revenueTexts),
          },
          Details([
            (
              t('Staat', 'The state'),
              t('Bund, Länder, Gemeinden und Sozialversicherungen zusammen. Zahlungen untereinander sind herausgerechnet. Deshalb sind die Summen viel höher als der Bundeshaushalt.',
                  'Federal, state and local governments and social insurance together. Payments between them are taken out. That is why the totals are much higher than the federal budget.'),
            ),
            (
              t('Inflation', 'Inflation'),
              t('Gerechnet wird mit der Preisentwicklung der gesamten Wirtschaftsleistung (BIP-Deflator).', 'Calculated with the price development of the whole economy (GDP deflator).'),
            ),
            (
              t('Bereiche', 'Groups'),
              t('Die Ausgaben nach Bereichen erscheinen etwa ein Jahr später als die Summen. Die Einteilung ist international einheitlich. Quelle: Eurostat.', 'Spending by purpose is published about a year later than the totals. The groups are the same in all countries. Source: Eurostat.'),
            ),
          ]),
        ],
      ),
    );
  }

  Widget _chart(List<ChartSeries> series, String label, Texts t) => Panel(
    child: TrendChart(
      fromZero: true,
      periods: widget.budget.years,
      series: series,
      format: (v) => _metric.text(v, t),
      axisFormat: (v, digits) => _metric.axis(v, digits, t),
      periodName: (p) => p,
      label: label,
    ),
  );

  List<Widget> _total(Texts t) {
    final b = widget.budget;
    final last = b.years.length - 1;
    final (out, into) = (b.spendingTotal[last], b.revenueTotal[last]);
    final net = b.investment[last] - b.wear[last];
    final below = [for (var i = 0; i <= last; i++) if (b.investment[i] < b.wear[i]) b.years[i]];
    return [
      _chart([
        ChartSeries(t('Ausgaben', 'Spending'), Palette.series[1], _metric.all(b, b.spendingTotal)),
        ChartSeries(t('Einnahmen', 'Revenue'), Palette.series[0], _metric.all(b, b.revenueTotal)),
      ], t('Liniendiagramm: Einnahmen und Ausgaben des Staates', 'Line chart: revenue and spending of the state'), t),
      Explain(
        t(
          'Liegen die Ausgaben über den Einnahmen, muss der Staat neue Schulden machen. ${b.years.last} gab er ${t.euroBillions(out)} aus und nahm ${t.euroBillions(into)} ein. ${out > into ? 'Es fehlten' : 'Übrig blieben'} ${t.euroBillions((out - into).abs())}.',
          'If spending is higher than revenue, the state has to take on new debt. In ${b.years.last} it spent ${t.euroBillions(out)} and took in ${t.euroBillions(into)}. ${out > into ? 'The gap was' : 'The surplus was'} ${t.euroBillions((out - into).abs())}.',
        ),
      ),
      const SizedBox(height: 10),
      Heading(t('Baut der Staat mehr, als verschleißt?', 'Does the state build more than wears out?')),
      const SizedBox(height: 6),
      Text(
        t('Straßen, Schulen, Fahrzeuge und Software nutzen sich ab. Liegen die Investitionen darunter, schrumpft das öffentliche Vermögen.', 'Roads, schools, vehicles and software wear out. If investment is lower than that, public assets shrink.'),
        style: mutedText,
      ),
      const SizedBox(height: 12),
      _chart([
        ChartSeries(t('Investitionen', 'Investment'), Palette.series[0], _metric.all(b, b.investment)),
        ChartSeries(t('Verschleiß', 'Wear'), Palette.series[1], _metric.all(b, b.wear)),
      ], t('Liniendiagramm: Investitionen des Staates und Verschleiß', 'Line chart: investment of the state and wear'), t),
      Explain(
        t(
          '${b.years.last} investierte der Staat ${t.euroBillions(net.abs())} ${net < 0 ? 'weniger' : 'mehr'}, als an Wert verloren ging.${below.isEmpty ? '' : ' In ${below.length} der ${b.years.length} Jahre seit ${b.years.first} war es umgekehrt, zuletzt ${below.last}.'}',
          'In ${b.years.last} the state invested ${t.euroBillions(net.abs())} ${net < 0 ? 'less' : 'more'} than was lost in value.${below.isEmpty ? '' : ' In ${below.length} of the ${b.years.length} years since ${b.years.first} it was the other way round, most recently in ${below.last}.'}',
        ),
      ),
    ];
  }

  List<Widget> _groups(Texts t, List<BudgetGroup> groups, int index, Color color, Map<String, GroupText> texts) {
    final b = widget.budget;
    final rows = [for (final g in groups) (group: g, value: _metric.of(b, g.values[index]!, index))]..sort((x, y) => y.value.compareTo(x.value));
    final sum = rows.fold(0.0, (s, r) => s + r.value);
    final top = [for (final r in rows.take(3)) t(texts[r.group.key]!.$1.$1, texts[r.group.key]!.$1.$2)];
    final part = t.percent(rows.take(3).fold(0.0, (s, r) => s + r.value) / sum * 100, 0);
    final spending = texts == spendingTexts;
    return [
      Heading(spending ? t('Wofür? (${b.years[index]})', 'What for? (${b.years[index]})') : t('Woher? (${b.years[index]})', 'Where from? (${b.years[index]})')),
      const SizedBox(height: 4),
      Text(t('Tippe auf einen Bereich: Was gehört dazu, und wie hat er sich entwickelt?', 'Tap a group: what belongs to it, and how has it developed?'), style: mutedText),
      const SizedBox(height: 10),
      for (final r in rows)
        _GroupRow(
          name: t(texts[r.group.key]!.$1.$1, texts[r.group.key]!.$1.$2),
          value: _metric.text(r.value, t),
          share: r.value / rows.first.value,
          color: color,
          onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => _GroupPage(b, r.group, texts[r.group.key]!, index, _metric, r.value / sum, color))),
        ),
      const SizedBox(height: 8),
      Explain(
        t('Je länger der Balken, desto mehr Geld ${spending ? 'fließt in den Bereich' : 'nimmt der Staat dort ein'}. Die drei größten sind ${top[0]}, ${top[1]} sowie ${top[2]}: zusammen $part aller ${spending ? 'Ausgaben' : 'Einnahmen'}.',
            'The longer the bar, the more money ${spending ? 'goes into it' : 'comes in there'}. The three largest are ${top[0]}, ${top[1]} as well as ${top[2]}: together $part of all ${spending ? 'spending' : 'revenue'}.'),
      ),
    ];
  }
}

class _GroupRow extends StatelessWidget {
  const _GroupRow({required this.name, required this.value, required this.share, required this.color, required this.onTap});

  final String name, value;
  final double share;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: Text(name, style: const TextStyle(fontSize: 15, height: 1.3))),
                      const SizedBox(width: 10),
                      Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, fontFeatures: [FontFeature.tabularFigures()])),
                    ],
                  ),
                  const SizedBox(height: 6),
                  FractionallySizedBox(
                    widthFactor: share.clamp(0.01, 1.0),
                    child: Container(height: 9, decoration: BoxDecoration(color: color, borderRadius: const BorderRadius.horizontal(right: Radius.circular(4)))),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Palette.muted),
          ],
        ),
      ),
    ),
  );
}

/// One group: what belongs to it, its parts and its development.
class _GroupPage extends StatelessWidget {
  const _GroupPage(this.budget, this.group, this.texts, this.index, this.metric, this.share, this.color);

  final Budget budget;
  final BudgetGroup group;
  final GroupText texts;
  final int index;
  final BudgetMetric metric;
  final double share;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    final b = budget;
    final name = t(texts.$1.$1, texts.$1.$2);
    final past = index - 10;
    final (now, before) = (metric.of(b, group.values[index]!, index), metric.of(b, group.values[past]!, past));
    final year = b.years[past];
    final part = t.percent(share * 100);
    final change = metric == BudgetMetric.share
        ? t(' $year waren es ${metric.text(before, t)} der Wirtschaftsleistung.', ' In $year it was ${metric.text(before, t)} of GDP.')
        : before < 0.5
        ? ''
        : t(' Das sind ${t.signedPercent((now / before - 1) * 100, 0)} gegenüber $year, nach Abzug der Inflation${metric == BudgetMetric.person ? ' und je Einwohner' : ''}.',
            ' That is ${t.signedPercent((now / before - 1) * 100, 0)} compared with $year, after inflation${metric == BudgetMetric.person ? ' and per person' : ''}.');
    final parts = [...group.parts]..sort((x, y) => y.value.compareTo(x.value));
    return Scaffold(
      appBar: AppBar(title: Text(name)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          Text(t(texts.$2.$1, texts.$2.$2), style: const TextStyle(fontSize: 15.5, height: 1.5)),
          const SizedBox(height: 14),
          if (parts.isNotEmpty)
            Panel(
              child: Column(
                children: [
                  for (final (i, p) in parts.indexed) ...[
                    if (i > 0) const Divider(height: 15),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: Text(t(partTexts[p.key]!.$1, partTexts[p.key]!.$2), style: const TextStyle(height: 1.35))),
                        const SizedBox(width: 12),
                        Text(metric.text(metric.of(b, p.value, index), t), style: const TextStyle(fontWeight: FontWeight.w600, fontFeatures: [FontFeature.tabularFigures()])),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          Panel(
            child: TrendChart(
              fromZero: true,
              periods: b.years.sublist(0, index + 1),
              series: [ChartSeries(name, color, metric.all(b, group.values).sublist(0, index + 1))],
              format: (v) => metric.text(v, t),
              axisFormat: (v, digits) => metric.axis(v, digits, t),
              periodName: (p) => p,
              label: t('Liniendiagramm: $name', 'Line chart: $name'),
            ),
          ),
          Explain('${group.isSpending ? t('$part aller Ausgaben ${b.years[index]}.', '$part of all spending in ${b.years[index]}.') : t('$part aller Einnahmen ${b.years[index]}.', '$part of all revenue in ${b.years[index]}.')}$change'),
          Text(metric.note(t, b.years.last), style: mutedText),
        ],
      ),
    );
  }
}
