/// Government debt: countries over time, one country against its GDP, and a ranking.
library;

import 'package:material_ui/material_ui.dart';

import 'charts.dart';
import 'data.dart';
import 'texts.dart';
import 'ui.dart';

enum _View { compare, country, ranking }

class DebtPage extends StatefulWidget {
  const DebtPage(this.debt, {super.key});

  final Debt debt;

  @override
  State<DebtPage> createState() => _DebtPageState();
}

class _DebtPageState extends State<DebtPage> {
  static const _max = 6;

  _View _view = _View.compare;

  /// Country code -> colour slot. A country keeps its colour while it is shown.
  final _chosen = {'DEU': 0, 'FRA': 1, 'ITA': 2, 'USA': 3, 'JPN': 4, 'CHN': 5};
  String _code = 'DEU';
  DebtMetric _metric = DebtMetric.ratio;
  bool _real = true;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t('Staatsschulden', 'Government debt'))),
      body: ListView(
        key: PageStorageKey('debt${_view.name}'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          Choice<_View>(
            selected: _view,
            options: {_View.compare: t('Vergleich', 'Compare'), _View.country: t('Ein Land', 'One country'), _View.ranking: t('Rangliste', 'Ranking')},
            onChanged: (v) => setState(() => _view = v),
          ),
          const SizedBox(height: 14),
          ...switch (_view) {
            _View.compare => _compare(t),
            _View.country => _country(t),
            _View.ranking => _ranking(t),
          },
          const SizedBox(height: 4),
          Details([
            (
              t('Schulden', 'Debt'),
              t('Bruttoschulden des gesamten Staates, also Bund, Länder, Gemeinden und Sozialversicherungen, nach der einheitlichen Abgrenzung des Internationalen Währungsfonds. Vermögen des Staates ist nicht abgezogen. In Japan ist dieses Vermögen besonders groß.',
                  'Gross debt of the whole state: federal, regional and local governments and social insurance, using the uniform definition of the International Monetary Fund. Assets of the state are not deducted. In Japan these assets are particularly large.'),
            ),
            (t('Wirtschaftsleistung', 'GDP'), t('Bruttoinlandsprodukt, der Wert aller Waren und Dienste eines Jahres.', 'Gross domestic product, the value of all goods and services of a year.')),
            (
              t('China', 'China'),
              t('Schulden von Finanzierungsgesellschaften der Provinzen und Städte sind nur teilweise enthalten. Mit ihnen läge der Wert deutlich höher.',
                  'Debt of the financing companies of provinces and cities is only partly included. With it the figure would be clearly higher.'),
            ),
            (
              t('Irland und Luxemburg', 'Ireland and Luxembourg'),
              t('Internationale Konzerne lassen die Wirtschaftsleistung größer erscheinen, als sie für die Menschen dort ist.', 'International corporations make GDP look larger than it is for the people there.'),
            ),
            (
              t('Letztes Jahr', 'Latest year'),
              t('Für manche Länder sind die Werte geschätzt. „EU zusammen“ ist eine eigene Berechnung.', 'For some countries the figures are estimates. “EU together” is our own calculation.'),
            ),
            (
              t('Inflation', 'Inflation'),
              t('„Ohne Inflation“ heißt, dass alle Jahre in Preisen des letzten Jahres stehen. Das Verhältnis von Schulden zu Leistung bleibt dabei gleich.', '“After inflation” means that all years are shown at the prices of the latest year. The ratio of debt to GDP stays the same.'),
            ),
            (
              t('Dollarbeträge', 'Dollar amounts'),
              t('Sie hängen vom Wechselkurs ab und zeigen nicht, wie viel man sich in einem Land dafür kaufen kann. Für Vergleiche zwischen Ländern eignet sich der Prozentwert am besten.', 'They depend on the exchange rate and do not show what the money buys in a country. Percentages are best for comparing countries.'),
            ),
          ]),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- countries over time

  List<Widget> _compare(Texts t) => [
    Text(t('Schulden in Prozent der jährlichen Wirtschaftsleistung', 'Debt as a percentage of yearly GDP'), style: mutedText),
    const SizedBox(height: 12),
    Panel(
      child: TrendChart(
        fromZero: true,
        height: 280,
        events: const [ChartEvent.finance, ChartEvent.corona],
        periods: widget.debt.years,
        series: [
          for (final MapEntry(key: code, value: slot) in _chosen.entries)
            ChartSeries(t.name(widget.debt.byCode(code).name), Palette.series[slot], widget.debt.byCode(code).ratio),
        ],
        format: t.percent,
        axisFormat: t.percent,
        periodName: (p) => p,
        label: t('Liniendiagramm: Staatsschulden in Prozent der Wirtschaftsleistung', 'Line chart: government debt as a percentage of GDP'),
      ),
    ),
    Explain(_compareText(t)),
    OutlinedButton.icon(onPressed: _pickCountries, icon: const Icon(Icons.tune, size: 19), label: Text(t('Länder wählen', 'Choose countries'))),
  ];

  String _compareText(Texts t) {
    final shown = [for (final code in _chosen.keys) widget.debt.byCode(code)]..sort((a, b) => b.ratio.last!.compareTo(a.ratio.last!));
    String name(Country c) => '${t.name(c.name)} (${t.percent(c.ratio.last!, 0)})';
    final year = widget.debt.years.last;
    return t('Bei ${t.percent(100, 0)} sind die Schulden so hoch wie alles, was ein Land in einem Jahr erwirtschaftet. ', 'At ${t.percent(100, 0)}, debt is as high as everything a country produces in one year. ') +
        (shown.length > 1
            ? t('Von den gezeigten Ländern liegt $year ${name(shown.first)} am höchsten und ${name(shown.last)} am niedrigsten.', 'Of the countries shown, ${name(shown.first)} is highest and ${name(shown.last)} lowest in $year.')
            : '$year: ${name(shown.first)}.');
  }

  Future<void> _pickCountries() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => StatefulBuilder(
      builder: (context, update) {
        final t = Texts.of(context);
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.75,
          maxChildSize: 0.95,
          builder: (context, scroll) => ListView(
            controller: scroll,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(t('Bis zu $_max Länder vergleichen', 'Compare up to $_max countries'), style: titleText),
              ),
              for (final c in widget.debt.sorted(t))
                CheckboxListTile(
                  value: _chosen.containsKey(c.code),
                  title: Text(t.name(c.name)),
                  secondary: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: _chosen.containsKey(c.code) ? Palette.series[_chosen[c.code]!] : Colors.transparent),
                  ),
                  // At least one country stays; more than six lines are not readable.
                  onChanged: (_chosen.containsKey(c.code) ? _chosen.length > 1 : _chosen.length < _max) ? (_) => update(() => _toggle(c.code)) : null,
                ),
            ],
          ),
        );
      },
    ),
  );

  void _toggle(String code) => setState(() {
    if (_chosen.remove(code) != null) return;
    _chosen[code] = [for (var i = 0; i < _max; i++) i].firstWhere((slot) => !_chosen.containsValue(slot));
  });

  // ---------------------------------------------------------------- one country

  static const _currencies = {
    'EUR': ('Euro', 'euros'), 'USD': ('US-Dollar', 'US dollars'), 'JPY': ('Yen', 'yen'), 'CNY': ('Yuan', 'yuan'), //
    'PLN': ('Złoty', 'złoty'), 'SEK': ('schwedische Kronen', 'Swedish kronor'), 'DKK': ('dänische Kronen', 'Danish kroner'),
    'CZK': ('tschechische Kronen', 'Czech koruna'), 'RON': ('rumänische Lei', 'Romanian lei'), 'HUF': ('Forint', 'forint'),
  };

  List<Widget> _country(Texts t) {
    final debt = widget.debt;
    final c = debt.byCode(_code);
    final (gdp, amounts) = _real ? (c.real(c.gdp), c.real(c.debt)) : (c.gdp, c.debt);
    final large = [...gdp, ...amounts].nonNulls.any((v) => v >= 1000);
    final scale = large ? 1000.0 : 1.0;
    final (de, en) = _currencies[c.currency] ?? (c.currency, c.currency);
    final unit = t('${large ? 'Billionen' : 'Milliarden'} $de', '${large ? 'trillion' : 'billion'} $en');
    String amount(double v) => t.number(v / scale, v / scale >= 100 ? 0 : v / scale >= 10 ? 1 : 2);
    final share = c.ratio.last!;
    final name = t.name(c.name);
    final subject = switch (c.code) {
      'USA' => t('Die USA hatten', 'The USA had'),
      'NLD' => t('Die Niederlande hatten', 'The Netherlands had'),
      _ => t('$name hatte', '$name had'),
    };
    final months = t.number(share / 100 * 12, share < 100 ? 1 : 0);
    return [
      DropdownButtonFormField<String>(
        initialValue: _code,
        isExpanded: true,
        decoration: InputDecoration(labelText: t('Land', 'Country')),
        items: [for (final x in debt.sorted(t)) DropdownMenuItem(value: x.code, child: Text(t.name(x.name)))],
        onChanged: (code) => setState(() => _code = code!),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        children: [
          for (final real in [true, false])
            ChoiceChip(label: Text(real ? t('Ohne Inflation', 'After inflation') : t('Mit Inflation', 'With inflation')), selected: _real == real, onSelected: (_) => setState(() => _real = real)),
        ],
      ),
      const SizedBox(height: 8),
      Panel(
        child: TrendChart(
          fromZero: true,
          events: c.code == 'DEU' ? ChartEvent.usual : const [ChartEvent.finance, ChartEvent.corona],
          periods: debt.years,
          series: [
            ChartSeries(t('Wirtschaftsleistung', 'GDP'), Palette.series[0], gdp),
            ChartSeries(t('Schulden', 'Debt'), Palette.series[1], amounts),
          ],
          format: amount,
          unit: scale,
          axisFormat: (v, digits) => t.number(v / scale, digits),
          periodName: (p) => '$p, ${t('in', 'in')} $unit',
          label: t('Liniendiagramm: Schulden und Wirtschaftsleistung von $name in $unit', 'Line chart: debt and GDP of $name in $unit'),
        ),
      ),
      Explain(
        t(
          '$subject ${debt.years.last} Schulden von ${amount(c.debt.last!)} $unit. Das entspricht ${t.percent(share, 0)} der Wirtschaftsleistung, also dem Wert von etwa $months Monaten.',
          '$subject debt of ${amount(c.debt.last!)} $unit in ${debt.years.last}. That is ${t.percent(share, 0)} of GDP, or the value of about $months months.',
        ),
      ),
    ];
  }

  // ---------------------------------------------------------------- ranking

  List<Widget> _ranking(Texts t) {
    final rows = [
      for (final c in widget.debt.countries) (name: t.name(c.name), value: _metric.of(c), color: c.code == 'DEU' ? Palette.series[0] : const Color(0xFF5A6476), bold: c.code == 'DEU'),
      if (_metric == DebtMetric.ratio) (name: t('EU zusammen', 'EU together'), value: widget.debt.euRatio, color: Palette.muted, bold: true),
    ]..sort((a, b) => b.value.compareTo(a.value));
    final max = rows.first.value;
    final eu = t('EU zusammen', 'EU together'); // no rank of its own
    final ranks = {for (final (i, row) in rows.where((r) => r.name != eu).indexed) row.name: '${i + 1}'};
    return [
      Wrap(
        spacing: 8,
        children: [for (final m in DebtMetric.values) ChoiceChip(label: Text(m.label(t)), selected: _metric == m, onSelected: (_) => setState(() => _metric = m))],
      ),
      const SizedBox(height: 6),
      Explain(_metric.note(t, widget.debt.years.last)),
      for (final row in rows)
        MergeSemantics(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                SizedBox(width: 26, child: Text(ranks[row.name] ?? '', style: mutedText.copyWith(fontFeatures: const [FontFeature.tabularFigures()]))),
                Expanded(
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(row.name, style: TextStyle(fontSize: 15, fontWeight: row.bold ? FontWeight.w700 : FontWeight.w400))),
                          Text(
                            _metric.text(row.value, t),
                            style: TextStyle(fontSize: 15, fontWeight: row.bold ? FontWeight.w700 : FontWeight.w500, fontFeatures: const [FontFeature.tabularFigures()]),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      _RankBar(key: ValueKey(row.name), share: row.value / max, color: row.color, limit: _metric == DebtMetric.ratio ? 60 / max : null),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
    ];
  }
}

enum DebtMetric {
  ratio,
  person,
  total;

  String label(Texts t) => switch (this) {
    ratio => t('Zur Leistung', 'Relative to GDP'),
    person => t('Je Einwohner', 'Per person'),
    total => t('Insgesamt', 'Total'),
  };

  String note(Texts t, String year) => switch (this) {
    ratio => t('Schulden $year in Prozent der Wirtschaftsleistung. So lassen sich große und kleine Länder vergleichen. Der helle Strich zeigt die Grenze von ${t.percent(60, 0)} aus den EU-Verträgen.', 'Debt in $year as a percentage of GDP. This makes large and small countries comparable. The bright line marks the ${t.percent(60, 0)} limit in the EU treaties.'),
    person => t('Schulden $year je Einwohner, in US-Dollar zum Wechselkurs des Jahres. Reiche Länder stehen oft weit oben, weil sie auch mehr verdienen.', "Debt per person in $year, in US dollars at that year's exchange rate. Rich countries often rank high because they also earn more."),
    total => t('Alle Schulden $year, in US-Dollar zum Wechselkurs des Jahres. Große Länder stehen fast immer oben. Für einen fairen Vergleich eignet sich „Zur Leistung“ besser.', "All debt in $year, in US dollars at that year's exchange rate. Large countries are almost always at the top. “Relative to GDP” is better for a fair comparison."),
  };

  double of(Country c) => switch (this) {
    ratio => c.ratio.last!,
    person => c.debtPerPerson,
    total => c.debtUsd,
  };

  String text(double v, Texts t) => switch (this) {
    ratio => t.percent(v),
    person => t.dollar((v / 100).round() * 100),
    total => t.dollarBillions(v),
  };
}

class _RankBar extends StatelessWidget {
  const _RankBar({super.key, required this.share, required this.color, this.limit});

  final double share;
  final Color color;
  final double? limit;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: share),
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
      builder: (_, value, _) => SizedBox(
        height: 10,
        width: box.maxWidth,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: (box.maxWidth * value).clamp(2.0, box.maxWidth),
              decoration: BoxDecoration(color: color, borderRadius: const BorderRadius.horizontal(right: Radius.circular(4))),
            ),
            if (limit != null && limit! <= 1) Positioned(left: box.maxWidth * limit!, top: -2, bottom: -2, child: Container(width: 1.5, color: Palette.text)),
          ],
        ),
      ),
    ),
  );
}
