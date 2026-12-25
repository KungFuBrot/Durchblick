/// The Bundestag as a half circle: one dot per member, coloured by vote.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'texts.dart';
import 'ui.dart';

/// From left to right as they sit, seen from the visitors' gallery.
const _seating = ['linke', 'spd', 'gruene', 'fraktionslos', 'union', 'afd'];

class ParliamentChart extends StatefulWidget {
  const ParliamentChart(this.poll, {super.key});

  final Poll poll;

  @override
  State<ParliamentChart> createState() => _ParliamentChartState();
}

class _ParliamentChartState extends State<ParliamentChart> with SingleTickerProviderStateMixin {
  late final _grow = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context) ? _grow.value = 1 : _grow.forward();
  }

  @override
  void dispose() {
    _grow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    final poll = widget.poll;
    final parties = [...poll.parties]..sort((a, b) => _seating.indexOf(a.key).compareTo(_seating.indexOf(b.key)));
    final seats = [
      for (final p in parties)
        for (final MapEntry(key: side, value: n) in p.votes.sides(inverted: poll.inverted).entries) ...List.filled(n, sideColors[side]!),
    ];
    final sides = poll.total.sides(inverted: poll.inverted);
    return Semantics(
      label: [for (final s in Side.values) '${sides[s]} ${sideName(s, t)}'].join(', '),
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, box) {
            final width = math.min(box.maxWidth, 460.0);
            return Center(
              child: SizedBox(
                width: width,
                height: width * 0.52,
                child: Stack(
                  alignment: Alignment.bottomCenter,
                  children: [
                    Positioned.fill(child: CustomPaint(painter: _SeatPainter(seats, _grow))),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('${sides[Side.pro]} : ${sides[Side.contra]}', style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800, letterSpacing: -0.5, height: 1.1)),
                        Text(t('dafür : dagegen', 'for : against'), style: mutedText.copyWith(fontSize: 12)),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

const sideColors = {Side.pro: Palette.pro, Side.contra: Palette.contra, Side.abstain: Palette.abstain, Side.absent: Palette.absent};

/// Places [count] seats on rows of a half circle; returns (angle, radius 0-1), left to right.
List<(double, double)> seatPositions(int count, {int rows = 12, double inner = 0.42}) {
  final radii = [for (var r = 0; r < rows; r++) inner + (1 - inner) * r / (rows - 1)];
  final sum = radii.fold(0.0, (a, b) => a + b);
  final perRow = [for (final r in radii) (count * r / sum).floor()];
  for (var i = 0, rest = count - perRow.fold(0, (a, b) => a + b); i < rest; i++) {
    perRow[rows - 1 - i % rows]++;
  }
  return [
    for (var r = 0; r < rows; r++)
      for (var i = 0; i < perRow[r]; i++) (math.pi * (perRow[r] == 1 ? 0.5 : i / (perRow[r] - 1)), radii[r]),
  ]..sort((a, b) => a.$1 == b.$1 ? a.$2.compareTo(b.$2) : a.$1.compareTo(b.$1));
}

class _SeatPainter extends CustomPainter {
  _SeatPainter(this.colors, this.progress) : super(repaint: progress);

  final List<Color> colors;
  final Animation<double> progress;

  @override
  void paint(Canvas canvas, Size size) {
    final dot = size.width / 108;
    final radius = size.width / 2 - dot;
    final center = Offset(size.width / 2, size.height - dot);
    final positions = seatPositions(colors.length);
    final open = Curves.easeOutCubic.transform(progress.value) * math.pi;
    for (final (i, (angle, r)) in positions.indexed) {
      if (angle > open + 0.001) break;
      canvas.drawCircle(center + Offset(-math.cos(angle), -math.sin(angle)) * (radius * r), dot, Paint()..color = colors[i]);
    }
  }

  @override
  bool shouldRepaint(_SeatPainter old) => old.colors != colors;
}
