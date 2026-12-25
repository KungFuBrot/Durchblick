/// Line and column chart. The legend doubles as readout: it shows the latest values, or
/// those under the finger while it moves over the chart.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'ui.dart';

class ChartSeries {
  const ChartSeries(this.name, this.color, this.values);

  final String name;
  final Color color;
  final List<double?> values;
}

class TrendChart extends StatefulWidget {
  const TrendChart({
    super.key,
    required this.periods,
    required this.series,
    required this.format,
    required this.axisFormat,
    required this.periodName,
    required this.label,
    this.fromZero = false,
    this.columns = false,
    this.height = 230,
  });

  final List<String> periods;
  final List<ChartSeries> series;
  final String Function(double) format, axisFormat;
  final String Function(String) periodName;

  /// What a screen reader says about the chart, before the latest values.
  final String label;
  final bool fromZero;

  /// Columns around zero for the first series instead of lines.
  final bool columns;
  final double height;

  @override
  State<TrendChart> createState() => _TrendChartState();
}

class _TrendChartState extends State<TrendChart> {
  int? _touched;

  @override
  void didUpdateWidget(TrendChart old) {
    super.didUpdateWidget(old);
    if (old.periods.length != widget.periods.length) _touched = null;
  }

  void _touch(double dx, double width) {
    final n = widget.periods.length;
    final plot = ChartPainter.plotWidth(width);
    final t = (dx - ChartPainter.left) / plot;
    final i = widget.columns ? (t * n).floor() : (t * (n - 1)).round();
    setState(() => _touched = i.clamp(0, n - 1));
  }

  void _release() => setState(() => _touched = null);

  @override
  Widget build(BuildContext context) {
    final index = _touched ?? widget.periods.length - 1;
    String value(ChartSeries s, int i) => s.values[i] == null ? '–' : widget.format(s.values[i]!);
    final spoken = [for (final s in widget.series) '${s.name} ${value(s, widget.periods.length - 1)}'].join(', ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.periodName(widget.periods[index]), style: mutedText),
              const SizedBox(height: 6),
              Wrap(
                spacing: 16,
                runSpacing: 5,
                children: [for (final s in widget.series) _Readout(s, value(s, index), negative: widget.columns && (s.values[index] ?? 0) < 0)],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Semantics(
          label: '${widget.label}. ${widget.periodName(widget.periods.last)}: $spoken',
          child: LayoutBuilder(
            builder: (context, box) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => _touch(d.localPosition.dx, box.maxWidth),
              onHorizontalDragStart: (d) => _touch(d.localPosition.dx, box.maxWidth),
              onHorizontalDragUpdate: (d) => _touch(d.localPosition.dx, box.maxWidth),
              onHorizontalDragEnd: (_) => _release(),
              onHorizontalDragCancel: () {},
              child: CustomPaint(
                size: Size(box.maxWidth, widget.height),
                painter: ChartPainter(widget, _touched, MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3)),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Readout extends StatelessWidget {
  const _Readout(this.series, this.value, {required this.negative});

  final ChartSeries series;
  final String value;
  final bool negative;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 14,
        height: 3,
        decoration: BoxDecoration(color: negative ? Palette.contra : series.color, borderRadius: BorderRadius.circular(2)),
      ),
      const SizedBox(width: 6),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, fontFeatures: [FontFeature.tabularFigures()])),
      const SizedBox(width: 5),
      Flexible(child: Text(series.name, style: mutedText)),
    ],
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

class ChartPainter extends CustomPainter {
  ChartPainter(this.chart, this.touched, this.scaler);

  final TrendChart chart;
  final int? touched;
  final TextScaler scaler;

  static const left = 46.0, right = 10.0, top = 8.0, bottom = 24.0;
  static double plotWidth(double width) => width - left - right;

  TextPainter _text(String text) => TextPainter(
    text: TextSpan(text: text, style: const TextStyle(color: Palette.muted, fontSize: 11.5, fontFeatures: [FontFeature.tabularFigures()])),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final n = chart.periods.length;
    final all = [for (final s in chart.series) ...s.values.nonNulls];
    if (all.isEmpty || n < 2) return;
    var low = all.reduce(math.min);
    final high = all.reduce(math.max);
    if (chart.fromZero || chart.columns) low = math.min(0, low);
    final ticks = axisTicks(low, high);
    final width = plotWidth(size.width);
    final height = size.height - top - bottom;
    double y(double v) => top + height * (1 - (v - ticks.first) / (ticks.last - ticks.first));
    final band = width / n;
    double x(int i) => chart.columns ? left + band * (i + 0.5) : left + width * i / (n - 1);

    for (final t in ticks) {
      final zero = t == 0 && ticks.first < 0;
      canvas.drawLine(Offset(left, y(t)), Offset(left + width, y(t)), Paint()..color = zero ? Palette.axis : Palette.grid);
      final label = _text(chart.axisFormat(t));
      label.paint(canvas, Offset(left - 7 - label.width, y(t) - label.height / 2));
    }
    _years(canvas, size, x);

    if (touched != null && !chart.columns) {
      canvas.drawLine(Offset(x(touched!), top), Offset(x(touched!), top + height), Paint()..color = Palette.axis);
    }
    if (chart.columns) {
      _columns(canvas, x, y, band);
    } else {
      for (final s in chart.series) {
        _line(canvas, s, x, y);
      }
    }
  }

  /// First period of each year, thinned out until the labels fit.
  void _years(Canvas canvas, Size size, double Function(int) x) {
    final starts = [
      for (var i = 0; i < chart.periods.length; i++)
        if (i == 0 || chart.periods[i].substring(0, 4) != chart.periods[i - 1].substring(0, 4)) i,
    ];
    final labels = [for (final i in starts) _text(chart.periods[i].substring(0, 4))];
    final room = labels.first.width + 14;
    var free = double.negativeInfinity;
    // Counting from the end keeps the latest year visible.
    final every = math.max(1, (starts.length * room / plotWidth(size.width)).ceil());
    for (var k = (starts.length - 1) % every; k < starts.length; k += every) {
      final position = (x(starts[k]) - labels[k].width / 2).clamp(0.0, size.width - labels[k].width);
      if (position < free) continue;
      labels[k].paint(canvas, Offset(position, size.height - labels[k].height));
      free = position + room;
    }
  }

  void _columns(Canvas canvas, double Function(int) x, double Function(double) y, double band) {
    final width = math.min(24.0, math.max(2.0, band - 2));
    final values = chart.series.first.values;
    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      if (v == null) continue;
      final radius = Radius.circular(math.min(4, width / 2));
      final rect = Rect.fromLTRB(x(i) - width / 2, math.min(y(v), y(0)), x(i) + width / 2, math.max(y(v), y(0)));
      final color = v < 0 ? Palette.contra : chart.series.first.color;
      canvas.drawRRect(
        v < 0
            ? RRect.fromRectAndCorners(rect, bottomLeft: radius, bottomRight: radius)
            : RRect.fromRectAndCorners(rect, topLeft: radius, topRight: radius),
        Paint()..color = touched == null || touched == i ? color : color.withValues(alpha: 0.5),
      );
    }
  }

  void _line(Canvas canvas, ChartSeries s, double Function(int) x, double Function(double) y) {
    final path = Path();
    var gap = true; // years without a value interrupt the line
    for (var i = 0; i < s.values.length; i++) {
      final v = s.values[i];
      if (v != null) gap ? path.moveTo(x(i), y(v)) : path.lineTo(x(i), y(v));
      gap = v == null;
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = s.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    final dot = touched ?? s.values.lastIndexWhere((v) => v != null);
    if (dot < 0 || s.values[dot] == null) return;
    final center = Offset(x(dot), y(s.values[dot]!));
    canvas
      ..drawCircle(center, 6, Paint()..color = Palette.surface)
      ..drawCircle(center, 4, Paint()..color = s.color);
  }

  @override
  bool shouldRepaint(ChartPainter old) => old.chart != chart || old.touched != touched || old.scaler != scaler;
}
