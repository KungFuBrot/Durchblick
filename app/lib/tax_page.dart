/// Who bears which tax: burden by income, the "whale in the bathtub".
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'charts.dart';
import 'data.dart';
import 'texts.dart';
import 'ui.dart';

/// From the bottom layer to the top. The colours are checked for neighbours.
const _taxes = <String, ((String, String), (String, String), Color)>{
  'vat': (('Mehrwert- und Versicherungsteuer', 'VAT and insurance tax'), ('Mehrwertsteuer', 'VAT'), Color(0xFF338CED)),
  'energy': (('Energiesteuern und EEG-Umlage', 'Energy taxes and levy'), ('Energiesteuern', 'Energy taxes'), Color(0xFFE76624)),
  'tobacco': (('Tabak, Alkohol, Wetten', 'Tobacco, alcohol, betting'), ('Tabak, Alkohol', 'Tobacco, alcohol'), Color(0xFF00A888)),
  'property': (('Grund- und Kfz-Steuer', 'Property and vehicle tax'), ('Grund- und Kfz-Steuer', 'Property, vehicles'), Color(0xFFD28E05)),
  'passed_on': (('Steuern der Firmen in den Preisen', 'Company taxes hidden in prices'), ('In Preisen', 'In prices'), Color(0xFF7F889B)),
  'income': (('Einkommen- und Unternehmensteuern', 'Income and company taxes'), ('Einkommensteuer', 'Income tax'), Color(0xFFE24D8B)),
  'social': (('Sozialbeiträge', 'Social contributions'), ('Sozialbeiträge', 'Social contributions'), Color(0xFF0AAC23)),
};

String _group(Texts t, int i) => switch (i) {
  0 => t('Unterste 10 %', 'Bottom 10%'),
  9 => t('Oberste 10 %', 'Top 10%'),
  _ => t('${i + 1}. Zehntel', 'Tenth no. ${i + 1}'),
};

class TaxPage extends StatefulWidget {
  const TaxPage(this.burden, {super.key});

  final TaxBurden burden;

  @override
  State<TaxPage> createState() => _TaxPageState();
}

class _TaxPageState extends State<TaxPage> {
  /// null: all taxes on top of each other.
  String? _tax;
  int _selected = 4;

  void _touch(double dx, double width) {
    final i = ((dx - _LayerPainter.left) / (width - _LayerPainter.left - _LayerPainter.right) * 10).floor().clamp(0, 9);
    if (i == _selected) return;
    HapticFeedback.selectionClick();
    setState(() => _selected = i);
  }

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    final b = widget.burden;
    final tax = _tax;
    return Scaffold(
      appBar: AppBar(title: Text(t('Wer zahlt welche Steuern?', 'Who pays which taxes?'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          Text(
            t('Alle Haushalte sind nach Einkommen in zehn gleich große Gruppen geteilt. Gezeigt ist, wie viel Prozent ihres Bruttoeinkommens sie abgeben. Stand ${b.year}.',
                'All households are divided by income into ten groups of equal size. The chart shows what percentage of their gross income they pay. Figures for ${b.year}.'),
            style: mutedText,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _tax ?? '',
            isExpanded: true,
            decoration: InputDecoration(labelText: t('Anzeigen', 'Show')),
            items: [
              DropdownMenuItem(value: '', child: Text(t('Alle zusammen', 'All together'))),
              for (final MapEntry(key: id, value: x) in _taxes.entries) DropdownMenuItem(value: id, child: Text(t(x.$1.$1, x.$1.$2), overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => setState(() => _tax = v == '' ? null : v),
          ),
          const SizedBox(height: 12),
          Panel(child: tax == null ? _layers(t) : _single(t, tax)),
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 14),
            child: Text(
              t('Der „Wal in der Badewanne“: Unten trifft vor allem die Mehrwertsteuer, denn kleine Einkommen werden fast ganz ausgegeben. Oben überwiegt die Einkommensteuer. Die Sozialbeiträge, der „Wal“, belasten vor allem die Mitte: Unten gibt es wenig beitragspflichtigen Lohn, oben endet die Beitragspflicht an einer Obergrenze.',
                  'The “whale in the bathtub”: at the bottom VAT weighs most, because small incomes are spent almost completely. At the top income tax dominates. Social contributions, the “whale”, mainly burden the middle: at the bottom few wages are subject to them, at the top they end at a ceiling.'),
              style: const TextStyle(fontSize: 15.5, height: 1.5),
            ),
          ),
          Heading(t('Was wiegt für wen am meisten?', 'What weighs most for whom?')),
          const SizedBox(height: 4),
          Text(t('Die zwei größten Steuern, ohne Sozialbeiträge', 'The two largest taxes, without social contributions'), style: mutedText),
          const SizedBox(height: 10),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < 10; i++) ...[if (i > 0) const Divider(height: 17), _heaviest(t, i)],
              ],
            ),
          ),
          Details(title: t('Was genau verglichen wird', 'What exactly is compared'), [
            (
              t('Stand ${b.year}', 'Figures for ${b.year}'),
              t('Neuere Zahlen in dieser Aufteilung gibt es nicht. Seitdem ist die EEG-Umlage weggefallen, die meisten zahlen keinen Solidaritätszuschlag mehr, dazugekommen ist der CO₂-Preis. Eine Studie des RWI mit Daten von 2018 zeigt ein ähnliches Bild.',
                  'There are no newer figures in this detail. Since then the renewable energy levy has ended, most people no longer pay the solidarity surcharge, and a carbon price has been added. A study by RWI with data from 2018 shows a similar picture.'),
            ),
            (
              t('Einkommen', 'Income'),
              t('Löhne einschließlich Arbeitgeberanteil, Gewinne, Kapitalerträge, Renten und Sozialleistungen, umgerechnet auf die Haushaltsgröße.', 'Wages including the employer’s share, profits, returns on capital, pensions and benefits, adjusted for the size of the household.'),
            ),
            (
              t('Sozialbeiträge', 'Social contributions'),
              t('Einschließlich Arbeitgeberanteil. Anders als Steuern begründen sie oft eigene Ansprüche, zum Beispiel auf Rente.', 'Including the employer’s share. Unlike taxes, they often create entitlements of your own, for example to a pension.'),
            ),
            (
              t('Steuern in Preisen', 'Taxes in prices'),
              t('Firmen zahlen selbst Steuern, etwa auf Energie. Die Studie nimmt an, dass sie diese über die Preise weitergeben.', 'Companies pay taxes themselves, for example on energy. The study assumes that they pass them on through prices.'),
            ),
            (
              t('Unterstes Zehntel', 'Bottom tenth'),
              t('Hier wirkt die Last besonders hoch, weil oft mehr ausgegeben als eingenommen wird, zum Beispiel aus Erspartem oder mit Krediten.', 'The burden looks especially high here, because people often spend more than they take in, for example from savings or loans.'),
            ),
          ]),
          LinkButton(t('Studie des DIW Berlin', 'Study by DIW Berlin (German)'), b.source),
        ],
      ),
    );
  }

  Widget _layers(Texts t) {
    final b = widget.burden;
    final layers = [for (final MapEntry(key: id, value: x) in _taxes.entries) (name: t(x.$1.$1, x.$1.$2), color: x.$3, values: b.taxes[id]!)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${_group(t, _selected)}: ${t.percent(b.total[_selected])}', style: titleText.copyWith(color: Palette.accent)),
        const SizedBox(height: 8),
        for (final l in layers.reversed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2.5),
            child: Row(
              children: [
                Container(width: 11, height: 11, decoration: BoxDecoration(color: l.color, borderRadius: BorderRadius.circular(3))),
                const SizedBox(width: 9),
                Expanded(child: Text(l.name, style: const TextStyle(fontSize: 13.5))),
                Text(t.percent(l.values[_selected]), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, fontFeatures: [FontFeature.tabularFigures()])),
              ],
            ),
          ),
        const SizedBox(height: 10),
        Semantics(
          label: t('Flächendiagramm: Steuern und Sozialbeiträge in Prozent des Einkommens, vom untersten zum obersten Zehntel', 'Area chart: taxes and social contributions as a percentage of income, from the bottom to the top tenth'),
          child: LayoutBuilder(
            builder: (context, box) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => _touch(d.localPosition.dx, box.maxWidth),
              onHorizontalDragStart: (d) => _touch(d.localPosition.dx, box.maxWidth),
              onHorizontalDragUpdate: (d) => _touch(d.localPosition.dx, box.maxWidth),
              child: CustomPaint(
                size: Size(box.maxWidth, 260),
                painter: _LayerPainter([for (final l in layers) (l.color, l.values)], _selected, MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3), t),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(t('1 = niedrigste, 10 = höchste Einkommen. Tippe auf eine Gruppe.', '1 = lowest, 10 = highest incomes. Tap a group.'), style: mutedText.copyWith(fontSize: 12.5)),
      ],
    );
  }

  Widget _single(Texts t, String id) {
    final (name, _, color) = _taxes[id]!;
    return TrendChart(
      key: ValueKey(id),
      columns: true,
      periods: [for (var i = 0; i < 10; i++) '$i'],
      series: [ChartSeries(t(name.$1, name.$2), color, widget.burden.taxes[id]!)],
      format: t.percent,
      axisFormat: (v) => t.percent(v, v % 1 == 0 ? 0 : 1),
      periodName: (p) => _group(t, int.parse(p)),
      yearOf: (p) => '${int.parse(p) + 1}',
      label: t('Säulendiagramm: ${name.$1} in Prozent des Einkommens', 'Column chart: ${name.$2} as a percentage of income'),
    );
  }

  Widget _heaviest(Texts t, int i) {
    final ids = [for (final id in _taxes.keys) if (id != 'social') id]..sort((a, b) => widget.burden.taxes[b]![i].compareTo(widget.burden.taxes[a]![i]));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_group(t, i), style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Wrap(
          spacing: 16,
          runSpacing: 3,
          children: [
            for (final id in ids.take(2))
              Text.rich(
                TextSpan(
                  children: [
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Container(width: 10, height: 10, margin: const EdgeInsets.only(right: 7), decoration: BoxDecoration(color: _taxes[id]!.$3, borderRadius: BorderRadius.circular(3))),
                    ),
                    TextSpan(text: '${t(_taxes[id]!.$2.$1, _taxes[id]!.$2.$2)} ${t.percent(widget.burden.taxes[id]![i])}'),
                  ],
                ),
                style: mutedText,
              ),
          ],
        ),
      ],
    );
  }
}

class _LayerPainter extends CustomPainter {
  _LayerPainter(this.layers, this.selected, this.scaler, this.t);

  final List<(Color, List<double>)> layers;
  final int selected;
  final TextScaler scaler;
  final Texts t;

  static const left = 42.0, right = 4.0, top = 8.0, bottom = 24.0, max = 60.0;

  TextPainter _text(String text, Color color) => TextPainter(
    text: TextSpan(text: text, style: TextStyle(color: color, fontSize: 11.5, fontWeight: color == Palette.accent ? FontWeight.w700 : FontWeight.w400)),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final (width, height) = (size.width - left - right, size.height - top - bottom);
    double x(int i) => left + (i + 0.5) / 10 * width;
    double y(double v) => top + height * (1 - v / max);
    for (var v = 0.0; v <= max; v += 20) {
      canvas.drawLine(Offset(left, y(v)), Offset(left + width, y(v)), Paint()..color = Palette.grid);
      final label = _text(t.percent(v, 0), Palette.muted);
      label.paint(canvas, Offset(left - 7 - label.width, y(v) - label.height / 2));
    }
    var below = List.filled(10, 0.0);
    for (final (color, values) in layers) {
      final above = [for (var i = 0; i < 10; i++) below[i] + values[i]];
      final area = smoothPath([for (var i = 0; i < 10; i++) Offset(x(i), y(above[i]))])
        ..extendWithPath(smoothPath([for (var i = 9; i >= 0; i--) Offset(x(i), y(below[i]))]), Offset.zero)
        ..close();
      canvas
        ..drawPath(area, Paint()..color = color.withValues(alpha: 0.9))
        ..drawPath(area, Paint()..color = Palette.surface..style = PaintingStyle.stroke..strokeWidth = 1.4);
      below = above;
    }
    canvas.drawLine(Offset(x(selected), top), Offset(x(selected), top + height), Paint()..color = Palette.text..strokeWidth = 1.5);
    for (var i = 0; i < 10; i++) {
      final label = _text('${i + 1}', i == selected ? Palette.accent : Palette.muted);
      label.paint(canvas, Offset(x(i) - label.width / 2, size.height - label.height));
    }
  }

  @override
  bool shouldRepaint(_LayerPainter old) => old.selected != selected || old.scaler != scaler || old.t.lang != t.lang || old.layers != layers;
}
