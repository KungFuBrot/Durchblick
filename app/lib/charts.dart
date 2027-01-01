/// Line and column chart, and a small sparkline for overviews. The legend doubles as
/// readout: it shows the latest values, or those under the finger.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'texts.dart';
import 'ui.dart';

class ChartSeries {
  const ChartSeries(this.name, this.color, this.values);

  final String name;
  final Color color;
  final List<double?> values;
}

/// Dated events, shown as dashed lines in every chart over time. The website has the same list in chart.js.
enum ChartEvent {
  agenda('Agenda 2010', 'Agenda 2010', (2003, 3)),
  finance('Finanzkrise', 'Financial crisis', (2008, 9)),
  corona('Corona', 'Covid', (2020, 3), (2022, 12)),
  chatgpt('ChatGPT', 'ChatGPT', (2022, 11));

  /// For most charts; those about work, AI and shares show [values], also with ChatGPT.
  static const usual = [agenda, finance, corona];

  const ChartEvent(this.de, this.en, this.from, [this.until]);

  final String de, en;

  /// Year and month.
  final (int, int) from;
  final (int, int)? until;

  static final _calendar = RegExp(r'^\d{4}(-Q[1-4]|-\d{2})?$');

  /// Positions of beginning and end among [periods] such as 2003, 2003-Q1 or 2003-03; null if it is not among them.
  (int, int?)? placeIn(List<String> periods) {
    if (!periods.every(_calendar.hasMatch)) return null;
    int find((int, int) date) {
      final (year, month) = date;
      final form = periods.first;
      return periods.indexOf(form.length == 4 ? '$year' : form.contains('Q') ? '$year-Q${(month / 3).ceil()}' : '$year-${'$month'.padLeft(2, '0')}');
    }

    final start = find(from);
    if (start < 0) return null;
    final end = until == null ? -1 : find(until!);
    return (start, end > start ? end : null);
  }
}

/// What the dashed lines mean, in the same words as at the foot of the website.
String eventText(Texts t) => t(
  'Agenda 2010 (Reformen am Arbeitsmarkt, angekündigt im März 2003, Hartz IV ab 2005), Finanzkrise (Pleite der Bank Lehman Brothers im September 2008), Corona (März 2020 bis Ende 2022) und ChatGPT (veröffentlicht am 30. November 2022). Sie zeigen nur den Zeitpunkt, nicht, ob das Ereignis der Grund für eine Veränderung war.',
  'Agenda 2010 (labour market reforms, announced in March 2003, new basic income support from 2005), financial crisis (collapse of the bank Lehman Brothers in September 2008), Covid (March 2020 to the end of 2022) and ChatGPT (released on 30 November 2022). They only show the date, not whether the event caused a change.',
);

/// An event in a chart: its positions, and where its name stands above the plot.
class EventMark {
  EventMark(this.name, this.from, this.until, this.x, this.half);

  final String name;
  final int from;
  final int? until;

  /// Middle and half the width of the name.
  final double x, half;

  /// Names that would touch stand in different rows.
  int row = 0;

  static List<EventMark> place(Iterable<EventMark> marks) {
    final placed = <EventMark>[];
    for (final m in marks) {
      while (placed.any((o) => o.row == m.row && (o.x - m.x).abs() < o.half + m.half)) {
        m.row++;
      }
      placed.add(m);
    }
    return placed;
  }
}

class TrendChart extends StatefulWidget {
  const TrendChart({
    super.key,
    required this.periods,
    required this.series,
    required this.format,
    required this.axisFormat,
    this.unit = 1,
    required this.periodName,
    required this.label,
    this.fromZero = false,
    this.columns = false,
    this.height = 250,
    this.yearOf = _firstFour,
    this.lastKnown,
    this.projection = '',
    this.events = ChartEvent.usual,
  });

  final List<String> periods;
  final List<ChartSeries> series;
  final String Function(double) format;

  /// Label of the scale; the second value is the number of decimals its steps need.
  final String Function(double, int) axisFormat;

  /// What the scale counts in, for example 1e6 for millions.
  final double unit;
  final String Function(String) periodName;

  /// Label below the axis; equal neighbours get only one.
  final String Function(String) yearOf;
  static String _firstFour(String period) => period.substring(0, 4);

  /// What a screen reader says about the chart, before the latest values.
  final String label;
  final bool fromZero;

  /// Period after which the values are a projection; the lines are dotted from there on.
  final String? lastKnown;

  /// The word for it, written into the chart.
  final String projection;

  /// Events that may be marked; those outside the periods are left out by themselves.
  final List<ChartEvent> events;

  /// Columns around zero for the first series instead of lines.
  final bool columns;
  final double height;

  @override
  State<TrendChart> createState() => _TrendChartState();
}

class _TrendChartState extends State<TrendChart> with SingleTickerProviderStateMixin {
  late final _draw = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  int? _touched;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _draw.value = 1;
    } else if (!_draw.isCompleted) {
      _draw.forward();
    }
  }

  @override
  void didUpdateWidget(TrendChart old) {
    super.didUpdateWidget(old);
    if (old.periods.length != widget.periods.length) _touched = null;
  }

  @override
  void dispose() {
    _draw.dispose();
    super.dispose();
  }

  void _touch(double dx, double width) {
    final n = widget.periods.length;
    final t = (dx - ChartPainter.left) / ChartPainter.plotWidth(width);
    final i = (widget.columns ? (t * n).floor() : (t * (n - 1)).round()).clamp(0, n - 1);
    if (i == _touched) return;
    HapticFeedback.selectionClick();
    setState(() => _touched = i);
  }

  void _release() => setState(() => _touched = null);

  @override
  Widget build(BuildContext context) {
    final index = _touched ?? widget.periods.length - 1;
    String value(ChartSeries s, int i) => s.values[i] == null ? '–' : widget.format(s.values[i]!);
    final spoken = [for (final s in widget.series) '${s.name} ${value(s, widget.periods.length - 1)}'].join(', ');
    final t = Texts.of(context);
    final events = [for (final e in widget.events) if (e.placeIn(widget.periods) case final place?) (t(e.de, e.en), place)];
    final marked = events.isEmpty ? '' : ' ${t('Eingezeichnet', 'Marked')}: ${[for (final (name, _) in events) name].join(', ')}.';
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 150),
                style: mutedText.copyWith(color: _touched == null ? Palette.muted : Palette.accent, fontWeight: _touched == null ? FontWeight.w400 : FontWeight.w600),
                child: Text(widget.periodName(widget.periods[index])),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [for (final s in widget.series) if (widget.lastKnown == null || s.values[index] != null) _Readout(s, value(s, index), negative: widget.columns && (s.values[index] ?? 0) < 0)],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Semantics(
          label: '${widget.label}.$marked ${widget.periodName(widget.periods.last)}: $spoken',
          child: LayoutBuilder(
            builder: (context, box) {
              final marks = ChartPainter.marks(events, widget, box.maxWidth, scaler);
              return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => _touch(d.localPosition.dx, box.maxWidth),
              onHorizontalDragStart: (d) => _touch(d.localPosition.dx, box.maxWidth),
              onHorizontalDragUpdate: (d) => _touch(d.localPosition.dx, box.maxWidth),
              onHorizontalDragEnd: (_) => _release(),
              child: RepaintBoundary(
                child: CustomPaint(
                  size: Size(box.maxWidth, widget.height + ChartPainter.roomFor(marks, scaler)),
                  painter: ChartPainter(widget, _touched, scaler, _draw, marks),
                ),
              ),
            );
            },
          ),
        ),
      ],
    );
  }
}

/// A small pill with colour, value and name.
class _Readout extends StatelessWidget {
  const _Readout(this.series, this.value, {required this.negative});

  final ChartSeries series;
  final String value;
  final bool negative;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(color: Palette.raised, borderRadius: BorderRadius.circular(9)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 9, height: 9, decoration: BoxDecoration(color: negative ? Palette.contra : series.color, shape: BoxShape.circle)),
        const SizedBox(width: 7),
        Flexible(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: series.name, style: const TextStyle(color: Palette.muted)),
                TextSpan(text: '  $value', style: const TextStyle(fontWeight: FontWeight.w700)),
              ],
            ),
            style: const TextStyle(fontSize: 13.5, fontFeatures: [FontFeature.tabularFigures()]),
          ),
        ),
      ],
    ),
  );
}

/// Round axis steps that enclose [low] and [high].
List<double> axisTicks(double low, double high, [int count = 4]) {
  if (high <= low) high = low + 1;
  final raw = (high - low) / count;
  final power = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
  final step = [1, 2, 2.5, 5, 10].map((f) => f * power).firstWhere((s) => s >= raw * (1 - 1e-9), orElse: () => 10 * power);
  final first = (low / step + 1e-9).floor();
  final last = (high / step - 1e-9).ceil();
  return [for (var i = first; i <= last; i++) i * step];
}

/// Decimals a step needs, so that an axis never shows 63 for 62.5.
int decimalsOf(double step) {
  for (var digits = 0; digits < 4; digits++) {
    final scaled = step * math.pow(10, digits);
    if ((scaled - scaled.round()).abs() < 1e-6) return digits;
  }
  return 4;
}

/// Which years get a label: all, every 2nd back from the latest, or round years (every 5th, 10th ...).
List<bool> labelledYears(List<String> years, double room) {
  final every = [1, 2, 5, 10, 20, 25, 50].firstWhere((n) => years.length / n <= room, orElse: () => 100);
  final calendar = years.every((y) => RegExp(r'^\d{4}$').hasMatch(y));
  return [
    for (final (i, y) in years.indexed)
      (!calendar ? i : every < 5 ? years.length - 1 - i : int.parse(y)) % every == 0,
  ];
}

/// A smooth line through [points] that never swings beyond them (monotone cubic after
/// Fritsch and Carlson). So the curve shows no highs or lows that are not in the data.
Path smoothPath(List<Offset> points) {
  final path = Path()..moveTo(points.first.dx, points.first.dy);
  final n = points.length;
  if (n < 3) {
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    return path;
  }
  final slope = [for (var i = 0; i < n - 1; i++) (points[i + 1].dy - points[i].dy) / (points[i + 1].dx - points[i].dx)];
  final tangent = [
    slope.first,
    for (var i = 1; i < n - 1; i++) slope[i - 1] * slope[i] <= 0 ? 0.0 : 2 * slope[i - 1] * slope[i] / (slope[i - 1] + slope[i]),
    slope.last,
  ];
  for (var i = 0; i < n - 1; i++) {
    final third = (points[i + 1].dx - points[i].dx) / 3;
    path.cubicTo(
      points[i].dx + third, points[i].dy + tangent[i] * third, //
      points[i + 1].dx - third, points[i + 1].dy - tangent[i + 1] * third, //
      points[i + 1].dx, points[i + 1].dy,
    );
  }
  return path;
}

/// Runs of neighbouring values; years without a value interrupt the line.
List<List<Offset>> _runs(List<double?> values, double Function(int) x, double Function(double) y) {
  final runs = <List<Offset>>[];
  var gap = true;
  for (final (i, v) in values.indexed) {
    if (v != null) {
      if (gap) runs.add([]);
      runs.last.add(Offset(x(i), y(v)));
    }
    gap = v == null;
  }
  return runs;
}

/// The colour below a line, fading out towards the bottom.
void _wash(Canvas canvas, Path line, List<Offset> run, double bottom, Color color, double strength) {
  final top = run.map((p) => p.dy).reduce(math.min);
  if (bottom - top < 1) return;
  final area = Path.from(line)
    ..lineTo(run.last.dx, bottom)
    ..lineTo(run.first.dx, bottom)
    ..close();
  canvas.drawPath(
    area,
    Paint()..shader = ui.Gradient.linear(Offset(0, top), Offset(0, bottom), [color.withValues(alpha: strength), color.withValues(alpha: 0)]),
  );
}

class ChartPainter extends CustomPainter {
  ChartPainter(this.chart, this.touched, this.scaler, this.progress, this.events) : super(repaint: progress);

  final TrendChart chart;
  final int? touched;
  final TextScaler scaler;
  final Animation<double> progress;
  final List<EventMark> events;

  static const left = 46.0, right = 12.0, margin = 10.0, bottom = 26.0;
  static double plotWidth(double width) => width - left - right;

  static double _xOf(TrendChart chart, double width, int i) =>
      chart.columns ? left + plotWidth(width) / chart.periods.length * (i + 0.5) : left + plotWidth(width) * (chart.periods.length > 1 ? i / (chart.periods.length - 1) : 0.5); // a series that has just begun stands in the middle

  static List<EventMark> marks(List<(String, (int, int?))> events, TrendChart chart, double width, TextScaler scaler) => EventMark.place([
    for (final (name, (from, until)) in events)
      () {
        final half = _label(name, scaler).width / 2 + 4;
        final middle = until == null ? _xOf(chart, width, from) : (_xOf(chart, width, from) + _xOf(chart, width, until)) / 2;
        return EventMark(name, from, until, middle.clamp(half, math.max(half, width - half)), half);
      }(),
  ]);

  static double _rowHeight(TextScaler scaler) => _label('X', scaler).height + 1;

  /// Height the names need above the plot.
  static double roomFor(List<EventMark> marks, TextScaler scaler) => marks.isEmpty ? 0 : _rowHeight(scaler) * (marks.map((m) => m.row).reduce(math.max) + 1);

  TextPainter _text(String text) => _label(text, scaler);
  static TextPainter _label(String text, TextScaler scaler) => TextPainter(
    text: TextSpan(text: text, style: const TextStyle(color: Palette.muted, fontSize: 11.5, fontFeatures: [FontFeature.tabularFigures()])),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final n = chart.periods.length;
    final all = [for (final s in chart.series) ...s.values.nonNulls];
    if (all.isEmpty) return;
    var low = all.reduce(math.min);
    final high = all.reduce(math.max);
    if (chart.fromZero || chart.columns) low = math.min(0, low);
    final top = margin + roomFor(events, scaler);
    final ticks = axisTicks(low, high);
    final digits = decimalsOf((ticks[1] - ticks[0]) / chart.unit);
    final width = plotWidth(size.width);
    final height = size.height - top - bottom;
    double y(double v) => top + height * (1 - (v - ticks.first) / (ticks.last - ticks.first));
    final band = width / n;
    double x(int i) => _xOf(chart, size.width, i);

    for (final v in ticks) {
      final zero = v == 0 && ticks.first < 0;
      canvas.drawLine(Offset(left, y(v)), Offset(left + width, y(v)), Paint()..color = zero ? Palette.axis : Palette.grid);
      final label = _text(chart.axisFormat(v, digits));
      label.paint(canvas, Offset(left - 8 - label.width, y(v) - label.height / 2));
    }
    _years(canvas, size, x);
    _events(canvas, x, top, top + height);

    final drawn = Curves.easeInOutCubic.transform(progress.value);
    if (chart.columns) {
      _columns(canvas, x, y, band, drawn);
      return;
    }
    if (touched != null) {
      canvas.drawLine(
        Offset(x(touched!), top),
        Offset(x(touched!), top + height),
        Paint()
          ..strokeWidth = 1.5
          ..shader = ui.Gradient.linear(Offset(0, top), Offset(0, top + height), [Palette.accent.withValues(alpha: 0), Palette.accent.withValues(alpha: 0.8)]),
      );
    }
    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(0, 0, left + (width + right) * drawn, size.height));
    // With many lines the washes would mix into a murky colour.
    final strength = chart.fromZero && chart.series.length <= 2 ? 0.26 : 0.0; // an area only means something above zero
    final cut = chart.lastKnown == null ? -1 : chart.periods.indexOf(chart.lastKnown!);
    if (cut >= 0) {
      canvas.drawLine(Offset(x(cut), top), Offset(x(cut), top + height), Paint()..color = Palette.axis);
      final label = _text(chart.projection);
      final crowded = chart.series.any((s) => s.values[cut] != null && y(s.values[cut]!) < top + 24); // lines start where the word would stand
      if (x(cut) + 6 + label.width < size.width) label.paint(canvas, Offset(x(cut) + 6, crowded ? top + height - label.height - 3 : top + 2));
    }
    for (final s in chart.series) {
      if (cut >= 0 && s.values.last != null) _dots(canvas, smoothPath([for (var i = cut; i < n; i++) Offset(x(i), y(s.values[i]!))]), s.color);
      for (final run in _runs(cut < 0 ? s.values : s.values.sublist(0, cut + 1), x, y)) {
        final path = smoothPath(run);
        if (strength > 0) _wash(canvas, path, run, top + height, s.color, strength);
        canvas.drawPath(
          path,
          Paint()
            ..color = s.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4
            ..strokeJoin = StrokeJoin.round
            ..strokeCap = StrokeCap.round,
        );
      }
    }
    canvas.restore();
    if (drawn < 1) return;
    for (final s in chart.series) {
      final dot = touched ?? s.values.lastIndexWhere((v) => v != null);
      if (dot < 0 || s.values[dot] == null) continue;
      final center = Offset(x(dot), y(s.values[dot]!));
      canvas
        ..drawCircle(center, touched == null ? 8 : 10, Paint()..color = s.color.withValues(alpha: 0.22))
        ..drawCircle(center, 5.5, Paint()..color = Palette.surface)
        ..drawCircle(center, 3.8, Paint()..color = s.color);
    }
  }

  void _dots(Canvas canvas, Path path, Color color) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 7) {
        canvas.drawPath(metric.extractPath(d, d + 2), paint);
      }
    }
  }

  /// Dashed lines with names above the plot; an event with an end also gets a faint area.
  void _events(Canvas canvas, double Function(int) x, double top, double bottom) {
    final paint = Paint()
      ..color = Palette.muted.withValues(alpha: 0.6)
      ..strokeWidth = 1;
    final row = _rowHeight(scaler);
    for (final m in events) {
      if (m.until != null) canvas.drawRect(Rect.fromLTRB(x(m.from), top, x(m.until!), bottom), Paint()..color = Palette.muted.withValues(alpha: 0.07));
      // The end of a span needs no line of its own where the next event already draws one
      final closed = m.until != null && !events.any((o) => o != m && (x(o.from) - x(m.until!)).abs() < 10);
      for (final i in [m.from, if (closed) m.until!]) {
        for (var y = i == m.from ? row * (m.row + 1) : top; y < bottom; y += 9) {
          canvas.drawLine(Offset(x(i), y), Offset(x(i), math.min(y + 5, bottom)), paint);
        }
      }
    }
    for (final m in events) {
      final name = _text(m.name);
      final place = Offset(m.x - name.width / 2, row * m.row);
      canvas.drawRect((place & name.size).inflate(2), Paint()..color = Palette.surface); // no line runs through the letters
      name.paint(canvas, place);
    }
  }

  /// First period of each year, thinned out until the labels fit.
  void _years(Canvas canvas, Size size, double Function(int) x) {
    final starts = [
      for (var i = 0; i < chart.periods.length; i++)
        if (i == 0 || chart.yearOf(chart.periods[i]) != chart.yearOf(chart.periods[i - 1])) i,
    ];
    final labels = [for (final i in starts) _text(chart.yearOf(chart.periods[i]))];
    final room = labels.first.width + 14;
    var free = double.negativeInfinity;
    final named = labelledYears([for (final i in starts) chart.yearOf(chart.periods[i])], plotWidth(size.width) / room);
    for (var k = 0; k < starts.length; k++) {
      if (!named[k]) continue;
      final position = (x(starts[k]) - labels[k].width / 2).clamp(0.0, size.width - labels[k].width);
      if (position < free) continue;
      labels[k].paint(canvas, Offset(position, size.height - labels[k].height));
      free = position + room;
    }
  }

  void _columns(Canvas canvas, double Function(int) x, double Function(double) y, double band, double drawn) {
    final width = math.min(24.0, math.max(2.0, band - 2));
    final values = chart.series.first.values;
    final radius = Radius.circular(math.min(4, width / 2));
    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      if (v == null || v == 0) continue;
      final end = y(0) + (y(v) - y(0)) * drawn;
      final rect = Rect.fromLTRB(x(i) - width / 2, math.min(end, y(0)), x(i) + width / 2, math.max(end, y(0)));
      final color = v < 0 ? Palette.contra : chart.series.first.color;
      final alpha = touched == null || touched == i ? 1.0 : 0.4;
      canvas.drawRRect(
        v < 0
            ? RRect.fromRectAndCorners(rect, bottomLeft: radius, bottomRight: radius)
            : RRect.fromRectAndCorners(rect, topLeft: radius, topRight: radius),
        Paint()..color = color.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(ChartPainter old) => old.chart != chart || old.touched != touched || old.scaler != scaler;
}

/// A line without axes, for overviews.
class Sparkline extends StatelessWidget {
  const Sparkline(this.values, this.color, {super.key, this.columns = false});

  final List<double?> values;
  final Color color;
  final bool columns;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(child: CustomPaint(size: Size.infinite, painter: _SparkPainter(values, color, columns)));
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.values, this.color, this.columns);

  final List<double?> values;
  final Color color;
  final bool columns;

  @override
  void paint(Canvas canvas, Size size) {
    final all = values.nonNulls.toList();
    if (all.length < 2) return;
    var low = all.reduce(math.min), high = all.reduce(math.max);
    if (columns) {
      low = math.min(0, low);
      high = math.max(0, high);
    }
    if (high == low) high = low + 1;
    const pad = 5.0;
    double y(double v) => pad + (size.height - 2 * pad) * (1 - (v - low) / (high - low));
    if (columns) {
      final band = size.width / values.length;
      for (final (i, v) in values.indexed) {
        if (v == null) continue;
        final rect = Rect.fromLTRB(band * i + 1, math.min(y(v), y(0)) - 0.5, band * (i + 1) - 1, math.max(y(v), y(0)) + 0.5);
        canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(2)), Paint()..color = v < 0 ? Palette.contra : color);
      }
      return;
    }
    double x(int i) => pad + (size.width - 2 * pad) * i / (values.length - 1);
    for (final run in _runs(values, x, y)) {
      final path = smoothPath(run);
      _wash(canvas, path, run, size.height, color, 0.3);
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
    final last = values.lastIndexWhere((v) => v != null);
    canvas.drawCircle(Offset(x(last), y(values[last]!)), 3.2, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SparkPainter old) => old.values != values || old.color != color;
}

/// Bars of equal length, each split into the same groups. The groups in [named], otherwise the
/// first and the last, stand with their values above each bar, because they can be too narrow for a label.
class SplitBars extends StatelessWidget {
  const SplitBars({super.key, required this.groups, required this.rows, required this.format, this.named});

  final List<(String, Color)> groups;
  final List<(String, List<double>)> rows;
  final List<int>? named;
  final String Function(double) format;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(spacing: 14, runSpacing: 5, children: [for (final (name, color) in groups) _key(color, name)]),
      for (final (name, values) in rows)
        Padding(
          padding: const EdgeInsets.only(top: 15),
          child: Semantics(
            label: '$name: ${[for (final (i, v) in values.indexed) '${groups[i].$1} ${format(v)}'].join(', ')}',
            child: ExcludeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 14,
                    runSpacing: 3,
                    children: [
                      Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      for (final i in named ?? [0, values.length - 1]) _key(groups[i].$2, format(values[i])),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SizedBox(
                      height: 38,
                      child: Row(
                        spacing: 2,
                        children: [for (final (i, v) in values.indexed) Expanded(flex: (math.max(v, 1) * 10).round(), child: _part(groups[i].$2, v))],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
    ],
  );

  Widget _part(Color color, double value) => ColoredBox(
    color: color,
    child: value < 9
        ? const SizedBox.expand()
        : Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(format(value), maxLines: 1, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color.computeLuminance() > 0.2 ? Palette.background : Palette.text)),
            ),
          ),
  );

  Widget _key(Color color, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(width: 11, height: 11, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
      const SizedBox(width: 6),
      Flexible(child: Text(text, style: const TextStyle(fontSize: 13, color: Palette.muted))),
    ],
  );
}
