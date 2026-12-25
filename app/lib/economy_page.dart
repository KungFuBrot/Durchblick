import 'package:material_ui/material_ui.dart';

import 'charts.dart';
import 'data.dart';
import 'format.dart';
import 'ui.dart';

class EconomyPage extends StatelessWidget {
  const EconomyPage({super.key, required this.data});

  final AppData data;

  @override
  Widget build(BuildContext context) {
    final e = data.economy;
    final labour = e.labour;
    final perJob = labour.last('unemployed') / labour.last('vacancies');
    return ListView(
      key: const PageStorageKey('economy'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: [
        _Tiles([
          ('Wachstum', '${signed(e.growth.last('value'))}\u00a0%', '${quarterName(e.growth.periods.last)}, zum Vorquartal'),
          ('Inflation', percent(e.inflation.last('value')), '${monthName(e.inflation.periods.last)}, zum Vorjahr'),
          ('Reallöhne', '${signed(e.realWages)}\u00a0%', 'Löhne nach Abzug der Inflation, zum Vorjahr'),
          ('Arbeitslose je Stelle', number(perJob, 1), monthName(labour.periods.last)),
        ]),
        const SizedBox(height: 12),
        _IncomeCard(e.income),
        _DebtCard(data.debt),
        _DebtCountryCard(data.debt),
        _GrowthCard(e.growth),
        _LabourCard(labour),
      ],
    );
  }
}

class _Tiles extends StatelessWidget {
  const _Tiles(this.items);

  final List<(String, String, String)> items;

  @override
  Widget build(BuildContext context) {
    Widget tile((String, String, String) item) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Palette.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: Palette.border)),
        child: MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.$1, style: mutedText),
              Text(item.$2, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.5)),
              Text(item.$3, style: mutedText.copyWith(fontSize: 12.5)),
            ],
          ),
        ),
      ),
    );
    return Column(
      children: [
        for (var i = 0; i < items.length; i += 2) ...[
          if (i > 0) const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [tile(items[i]), const SizedBox(width: 10), tile(items[i + 1])],
            ),
          ),
        ],
      ],
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.title, required this.subtitle, required this.children, this.info});

  final String title, subtitle;
  final List<Widget> children;
  final List<(String, String)>? info;

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Heading(title, info: info, style: titleText),
        Text(subtitle, style: mutedText),
        const SizedBox(height: 14),
        ...children,
      ],
    ),
  );
}

class _IncomeCard extends StatelessWidget {
  const _IncomeCard(this.income);

  final Series income;

  @override
  Widget build(BuildContext context) {
    String since(String key) => '${number(income.last(key) - 100)}\u00a0%';
    return _ChartCard(
      title: 'Löhne, Renten, Gewinne, Preise',
      subtitle: 'Jahr 2015 = 100',
      info: const [
        ('Zeitraum', 'Jeder Punkt fasst die letzten vier Quartale zusammen.'),
        ('Löhne', 'Bruttolöhne und -gehälter je Arbeitnehmer, einschließlich Teilzeit und Sonderzahlungen.'),
        ('Renten', 'Aktueller Rentenwert, also der Wert eines Rentenpunkts (bis 2022 West). Er zeigt die jährliche Rentenanpassung, nicht die Höhe einzelner Renten.'),
        ('Gewinne', 'Betriebsüberschuss aller Unternehmen und Einkommen der Selbstständigen, vor Abschreibungen und Steuern. Gewinne einzelner Konzerne können stark abweichen.'),
        ('Preise', 'Harmonisierter Verbraucherpreisindex. Liegt eine Linie über den Preisen, ist die Kaufkraft gestiegen.'),
      ],
      children: [
        TrendChart(
          periods: income.periods,
          series: [
            ChartSeries('Löhne', Palette.series[0], income.values['wages']!),
            ChartSeries('Gewinne', Palette.series[1], income.values['profits']!),
            ChartSeries('Renten', Palette.series[2], income.values['pensions']!),
            ChartSeries('Preise', Palette.series[3], income.values['prices']!),
          ],
          format: (v) => number(v, 1),
          axisFormat: number,
          periodName: (p) => 'Vier Quartale bis ${quarterName(p)}',
          label: 'Liniendiagramm: Löhne, Gewinne, Renten und Preise, 2015 gleich 100',
        ),
        const SizedBox(height: 12),
        Text(
          'Seit 2015 stiegen die Löhne um ${since('wages')}, die Gewinne um ${since('profits')}, die Renten um ${since('pensions')} und die Preise um ${since('prices')}.',
          style: const TextStyle(height: 1.45),
        ),
      ],
    );
  }
}

class _GrowthCard extends StatelessWidget {
  const _GrowthCard(this.growth);

  final Series growth;

  @override
  Widget build(BuildContext context) => _ChartCard(
    title: 'Wirtschaftswachstum',
    subtitle: 'Bruttoinlandsprodukt zum Vorquartal, preis- und saisonbereinigt',
    children: [
      TrendChart(
        columns: true,
        periods: growth.periods,
        series: [ChartSeries('zum Vorquartal', Palette.series[0], growth.values['value']!)],
        format: (v) => '${signed(v)}\u00a0%',
        axisFormat: (v) => '${number(v)}\u00a0%',
        periodName: quarterName,
        label: 'Säulendiagramm: Wirtschaftswachstum je Quartal',
      ),
    ],
  );
}

class _LabourCard extends StatelessWidget {
  const _LabourCard(this.labour);

  final Series labour;

  @override
  Widget build(BuildContext context) => _ChartCard(
    title: 'Arbeitslose und offene Stellen',
    subtitle: 'In Millionen',
    info: const [
      ('Offene Stellen', 'Gezählt sind Stellen, die Arbeitgeber der Bundesagentur für Arbeit melden. Tatsächlich gibt es mehr.'),
    ],
    children: [
      TrendChart(
        fromZero: true,
        periods: labour.periods,
        series: [
          ChartSeries('Arbeitslose', Palette.series[1], labour.values['unemployed']!),
          ChartSeries('offene Stellen', Palette.series[2], labour.values['vacancies']!),
        ],
        format: (v) => number(v / 1e6, 2),
        axisFormat: (v) => number(v / 1e6, 1),
        periodName: monthName,
        label: 'Liniendiagramm: Arbeitslose und offene Stellen in Millionen',
      ),
      const SizedBox(height: 4),
      const LinkButton('Mehr zum Arbeitsmarkt', 'https://kungfubrot.github.io/Jobmarkt/'),
    ],
  );
}

// ---------------------------------------------------------------- government debt

const _debtInfo = [
  ('Schulden', 'Bruttoschulden des gesamten Staates, also Bund, Länder, Gemeinden und Sozialversicherungen, nach der einheitlichen Abgrenzung des Internationalen Währungsfonds. Vermögen des Staates ist nicht abgezogen. In Japan ist dieses Vermögen besonders groß.'),
  ('Wirtschaftsleistung', 'Bruttoinlandsprodukt, der Wert aller Waren und Dienste eines Jahres.'),
  ('China', 'Schulden von Finanzierungsgesellschaften der Provinzen und Städte sind nur teilweise enthalten. Mit ihnen läge der Wert deutlich höher.'),
  ('Irland und Luxemburg', 'Internationale Konzerne lassen die Wirtschaftsleistung größer erscheinen, als sie für die Menschen dort ist.'),
  ('Letztes Jahr', 'Für manche Länder sind die Werte geschätzt. „EU zusammen“ ist eine eigene Berechnung.'),
];

class _DebtCard extends StatefulWidget {
  const _DebtCard(this.debt);

  final Debt debt;

  @override
  State<_DebtCard> createState() => _DebtCardState();
}

class _DebtCardState extends State<_DebtCard> {
  static const _max = 6;

  /// Country code -> colour slot. A country keeps its colour while it is shown.
  final _chosen = {'DEU': 0, 'FRA': 1, 'ITA': 2, 'USA': 3, 'JPN': 4, 'CHN': 5};

  @override
  Widget build(BuildContext context) {
    final debt = widget.debt;
    return _ChartCard(
      title: 'Staatsverschuldung',
      subtitle: 'Schulden in Prozent der jährlichen Wirtschaftsleistung',
      info: _debtInfo,
      children: [
        TrendChart(
          fromZero: true,
          periods: debt.years,
          series: [for (final MapEntry(key: code, value: slot) in _chosen.entries) ChartSeries(debt.byCode(code).name, Palette.series[slot], debt.byCode(code).ratio)],
          format: percent,
          axisFormat: (v) => '${number(v)}\u00a0%',
          periodName: (p) => p,
          label: 'Liniendiagramm: Staatsschulden in Prozent der Wirtschaftsleistung',
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(onPressed: _pickCountries, icon: const Icon(Icons.tune, size: 19), label: const Text('Länder wählen')),
            OutlinedButton.icon(
              onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => DebtRankingPage(debt))),
              icon: const Icon(Icons.bar_chart, size: 19),
              label: Text('Alle ${debt.countries.length} Länder'),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _pickCountries() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => StatefulBuilder(
      builder: (context, update) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        maxChildSize: 0.95,
        builder: (context, scroll) => ListView(
          controller: scroll,
          children: [
            const Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text('Bis zu $_max Länder vergleichen', style: titleText)),
            for (final c in widget.debt.sorted)
              CheckboxListTile(
                value: _chosen.containsKey(c.code),
                title: Text(c.name),
                secondary: Container(width: 16, height: 4, color: _chosen.containsKey(c.code) ? Palette.series[_chosen[c.code]!] : Colors.transparent),
                // At least one country stays; more than six lines are not readable.
                onChanged: _chosen.containsKey(c.code) ? (_chosen.length > 1 ? (_) => update(() => _toggle(c.code)) : null) : (_chosen.length < _max ? (_) => update(() => _toggle(c.code)) : null),
              ),
          ],
        ),
      ),
    ),
  );

  void _toggle(String code) => setState(() {
    if (_chosen.remove(code) != null) return;
    _chosen[code] = [for (var i = 0; i < _max; i++) i].firstWhere((slot) => !_chosen.containsValue(slot));
  });
}

const _currencies = {
  'EUR': 'Euro', 'USD': 'US-Dollar', 'JPY': 'Yen', 'CNY': 'Yuan', 'PLN': 'Złoty', 'SEK': 'schwedische Kronen', //
  'DKK': 'dänische Kronen', 'CZK': 'tschechische Kronen', 'RON': 'rumänische Lei', 'HUF': 'Forint',
};

class _DebtCountryCard extends StatefulWidget {
  const _DebtCountryCard(this.debt);

  final Debt debt;

  @override
  State<_DebtCountryCard> createState() => _DebtCountryCardState();
}

class _DebtCountryCardState extends State<_DebtCountryCard> {
  String _code = 'DEU';

  @override
  Widget build(BuildContext context) {
    final debt = widget.debt;
    final c = debt.byCode(_code);
    final large = [...c.gdp, ...c.debt].nonNulls.any((v) => v >= 1000);
    final scale = large ? 1000.0 : 1.0;
    final unit = '${large ? 'Billionen' : 'Milliarden'} ${_currencies[c.currency] ?? c.currency}';
    String amount(double v) => number(v / scale, v / scale >= 100 ? 0 : v / scale >= 10 ? 1 : 2);
    final share = c.ratio.last!;
    final subject = switch (c.code) { 'USA' => 'Die USA hatten', 'NLD' => 'Die Niederlande hatten', _ => '${c.name} hatte' };
    return _ChartCard(
      title: 'Schulden und Wirtschaftsleistung',
      subtitle: 'In $unit, in jeweiligen Preisen',
      info: _debtInfo,
      children: [
        DropdownButtonFormField<String>(
          initialValue: _code,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Land'),
          items: [for (final x in debt.sorted) DropdownMenuItem(value: x.code, child: Text(x.name))],
          onChanged: (code) => setState(() => _code = code!),
        ),
        const SizedBox(height: 16),
        TrendChart(
          fromZero: true,
          periods: debt.years,
          series: [ChartSeries('Wirtschaftsleistung', Palette.series[0], c.gdp), ChartSeries('Schulden', Palette.series[1], c.debt)],
          format: amount,
          axisFormat: (v) => number(v / scale, (v / scale) % 1 == 0 ? 0 : 1),
          periodName: (p) => p,
          label: 'Liniendiagramm: Schulden und Wirtschaftsleistung von ${c.name} in $unit',
        ),
        const SizedBox(height: 12),
        Text(
          '$subject ${debt.years.last} Schulden von ${amount(c.debt.last!)} $unit. Das entspricht ${number(share)}\u00a0% der Wirtschaftsleistung, '
          'also dem Wert von etwa ${number(share / 100 * 12, share < 100 ? 1 : 0)} Monaten.',
          style: const TextStyle(height: 1.45),
        ),
      ],
    );
  }
}

enum DebtMetric {
  ratio('Zur Leistung', 'In Prozent der jährlichen Wirtschaftsleistung. Der helle Strich zeigt die Grenze von 60\u00a0% aus den EU-Verträgen.'),
  person('Je Einwohner', 'In US-Dollar, umgerechnet zum Wechselkurs des Jahres.'),
  total('Insgesamt', 'In US-Dollar, umgerechnet zum Wechselkurs des Jahres.');

  const DebtMetric(this.label, this.note);

  final String label, note;

  double of(Country c) => switch (this) { ratio => c.ratio.last!, person => c.debtPerPerson, total => c.debtUsd };

  String text(double v) => switch (this) {
    ratio => percent(v),
    person => '${number((v / 100).round() * 100)}\u00a0\$',
    total => v >= 1000 ? '${number(v / 1000, 1)}\u00a0Bio.\u00a0\$' : '${number(v)}\u00a0Mrd.\u00a0\$',
  };
}

class DebtRankingPage extends StatefulWidget {
  const DebtRankingPage(this.debt, {super.key});

  final Debt debt;

  @override
  State<DebtRankingPage> createState() => _DebtRankingPageState();
}

class _DebtRankingPageState extends State<DebtRankingPage> {
  DebtMetric _metric = DebtMetric.ratio;

  @override
  Widget build(BuildContext context) {
    final rows = [
      for (final c in widget.debt.countries) (name: c.name, value: _metric.of(c), color: c.code == 'DEU' ? Palette.series[0] : const Color(0xFF5A6476), bold: c.code == 'DEU'),
      if (_metric == DebtMetric.ratio) (name: 'EU zusammen', value: widget.debt.euRatio, color: Palette.muted, bold: true),
    ]..sort((a, b) => b.value.compareTo(a.value));
    final max = rows.first.value;
    return Scaffold(
      appBar: AppBar(title: Text('Staatsschulden ${widget.debt.years.last}')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (final m in DebtMetric.values) ChoiceChip(label: Text(m.label), selected: _metric == m, onSelected: (_) => setState(() => _metric = m)),
            ],
          ),
          const SizedBox(height: 8),
          Text(_metric.note, style: mutedText),
          const SizedBox(height: 14),
          for (final row in rows)
            MergeSemantics(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(row.name, style: TextStyle(fontSize: 15, fontWeight: row.bold ? FontWeight.w700 : FontWeight.w400))),
                        Text(_metric.text(row.value), style: TextStyle(fontSize: 15, fontWeight: row.bold ? FontWeight.w700 : FontWeight.w500, fontFeatures: const [FontFeature.tabularFigures()])),
                      ],
                    ),
                    const SizedBox(height: 4),
                    _RankBar(share: row.value / max, color: row.color, limit: _metric == DebtMetric.ratio ? 60 / max : null),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RankBar extends StatelessWidget {
  const _RankBar({required this.share, required this.color, this.limit});

  final double share;
  final Color color;
  final double? limit;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SizedBox(
      height: 10,
      width: box.maxWidth,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: (box.maxWidth * share).clamp(2.0, box.maxWidth),
            decoration: BoxDecoration(color: color, borderRadius: const BorderRadius.horizontal(right: Radius.circular(4))),
          ),
          if (limit != null && limit! <= 1) Positioned(left: box.maxWidth * limit!, top: -2, bottom: -2, child: Container(width: 1.5, color: Palette.text)),
        ],
      ),
    ),
  );
}
