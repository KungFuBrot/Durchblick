/// Colours, theme and the small building blocks that all pages share.
library;

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'texts.dart';

abstract final class Palette {
  static const background = Color(0xFF0A0C11);
  static const surface = Color(0xFF12151C);
  static const raised = Color(0xFF1A1E27);
  static const border = Color(0x17FFFFFF);
  static const text = Color(0xFFEEF0F6);
  static const muted = Color(0xFFA3ABBB);
  static const accent = Color(0xFF8B9DFF);
  static const tint = Color(0x268B9DFF);
  static const grid = Color(0xFF262B36);
  static const axis = Color(0xFF475062);

  /// Chart series, checked for colour vision deficiencies on [surface]. Fixed order.
  static const series = [
    Color(0xFF338CED), Color(0xFFE76624), Color(0xFF00A888), //
    Color(0xFFD28E05), Color(0xFFE24D8B), Color(0xFF0AAC23),
  ];
  static const pro = Color(0xFF338CED);
  static const contra = Color(0xFFE76624);
  static const abstain = Color(0xFF8A92A3);
  static const absent = Color(0xFF343A47);
  static const good = Color(0xFF0AAC23);
  static const warn = Color(0xFFFBB315);
}

ThemeData appTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: Palette.accent, brightness: Brightness.dark).copyWith(
    primary: Palette.accent,
    onPrimary: Palette.background,
    surface: Palette.background,
    onSurface: Palette.text,
    onSurfaceVariant: Palette.muted,
    outline: const Color(0x40FFFFFF),
    outlineVariant: Palette.border,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: Palette.background,
    appBarTheme: const AppBarTheme(
      backgroundColor: Palette.background,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(color: Palette.text, fontSize: 20, fontWeight: FontWeight.w700),
    ),
    navigationBarTheme: const NavigationBarThemeData(backgroundColor: Palette.surface, indicatorColor: Color(0x338B9DFF)),
    dividerTheme: const DividerThemeData(color: Palette.border, space: 1, thickness: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Palette.surface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0x33FFFFFF)),
      ),
      helperMaxLines: 3,
      errorMaxLines: 3,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(64, 50), shape: shape, textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: Palette.surface, showDragHandle: true),
    snackBarTheme: const SnackBarThemeData(backgroundColor: Palette.raised, contentTextStyle: TextStyle(color: Palette.text), behavior: SnackBarBehavior.floating),
  );
}

const mutedText = TextStyle(color: Palette.muted, fontSize: 14, height: 1.4);
const titleText = TextStyle(fontSize: 17, fontWeight: FontWeight.w700, height: 1.3);

/// A rounded surface; tappable if [onTap] is set.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(16), this.border});

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final Color? border;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Material(
      color: Palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: border ?? Palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: SizedBox(width: double.infinity, child: child)),
      ),
    ),
  );
}

/// Two to four views side by side, one of them active. Equal widths, large targets.
class Choice<T> extends StatelessWidget {
  const Choice({super.key, required this.selected, required this.options, required this.onChanged});

  final T selected;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(color: Palette.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: Palette.border)),
    child: Row(
      children: [
        for (final MapEntry(key: value, value: name) in options.entries)
          Expanded(
            child: Semantics(
              button: true,
              selected: value == selected,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(value),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  constraints: const BoxConstraints(minHeight: 40),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                  decoration: BoxDecoration(color: value == selected ? Palette.accent : Colors.transparent, borderRadius: BorderRadius.circular(10)),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      name,
                      style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: value == selected ? Palette.background : Palette.muted),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Content of a sheet from below. The button always stays visible, and above the sheet
/// remains enough room to close it by tapping next to it.
class SheetBody extends StatelessWidget {
  const SheetBody({super.key, required this.child, required this.done});

  final Widget child;
  final String done;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.78),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 12), child: child)),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(context), child: Text(done))),
        ),
      ],
    ),
  );
}

/// Explanations that open on demand.
class Details extends StatelessWidget {
  const Details(this.parts, {super.key, this.title});

  final List<(String, String)> parts;
  final String? title;

  @override
  Widget build(BuildContext context) => Panel(
    padding: EdgeInsets.zero,
    child: Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        // Without a key of its own it would share its memory with the list around it.
        key: PageStorageKey('details ${parts.first.$1}'),
        title: Text(title ?? Texts.of(context)('Was genau gezählt wird', 'What exactly is counted'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (name, text) in parts)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text.rich(
                TextSpan(children: [TextSpan(text: '$name: ', style: const TextStyle(fontWeight: FontWeight.w700)), TextSpan(text: text)]),
                style: const TextStyle(fontSize: 14.5, height: 1.45),
              ),
            ),
        ],
      ),
    ),
  );
}

/// A list of short statements, each with a bold beginning.
class Points extends StatelessWidget {
  const Points(this.items, {super.key});

  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, (title, text)) in items.indexed) ...[
          if (i > 0) const Divider(height: 25),
          Text(title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, height: 1.35)),
          const SizedBox(height: 3),
          Text(text, style: const TextStyle(fontSize: 14.5, height: 1.45)),
        ],
      ],
    ),
  );
}

/// The short explanation that belongs below every chart.
class Explain extends StatelessWidget {
  const Explain(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 2, bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(Texts.of(context)('Kurz erklärt', 'In short'), style: const TextStyle(color: Palette.accent, fontSize: 13.5, fontWeight: FontWeight.w700)),
        const SizedBox(height: 3),
        Text(text, style: const TextStyle(fontSize: 15.5, height: 1.5)),
      ],
    ),
  );
}

/// Heading of a section.
class Heading extends StatelessWidget {
  const Heading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) =>
      Semantics(header: true, child: Text(text, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: -0.2)));
}

/// Opens an address in the browser. Only https, also for addresses from downloaded data.
Future<void> openLink(BuildContext context, String url) async {
  final messenger = ScaffoldMessenger.of(context);
  final failed = Texts.of(context)('Der Link ließ sich nicht öffnen.', 'The link could not be opened.');
  final uri = Uri.tryParse(url);
  var opened = false;
  if (uri != null && uri.scheme == 'https') {
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Object {
      opened = false;
    }
  }
  if (!opened) messenger.showSnackBar(SnackBar(content: Text(failed)));
}

class LinkButton extends StatelessWidget {
  const LinkButton(this.text, this.url, {super.key});

  final String text, url;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(
      style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
      onPressed: () => openLink(context, url),
      icon: const Icon(Icons.open_in_new, size: 18),
      label: Text(text),
    ),
  );
}

/// The app's sign, the same eye as on the website.
class EyeMark extends StatelessWidget {
  const EyeMark({super.key, this.size = 28});

  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(child: CustomPaint(size: Size.square(size), painter: _EyePainter()));
}

class _EyePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 32);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 32, 32), const Radius.circular(8)), Paint()..color = Palette.raised);
    final eye = Path()
      ..moveTo(4, 16)
      ..cubicTo(4, 16, 8.5, 8.5, 16, 8.5)
      ..cubicTo(23.5, 8.5, 28, 16, 28, 16)
      ..cubicTo(28, 16, 23.5, 23.5, 16, 23.5)
      ..cubicTo(8.5, 23.5, 4, 16, 4, 16)
      ..close();
    canvas
      ..drawPath(eye, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.4..strokeJoin = StrokeJoin.round..color = Palette.accent)
      ..drawCircle(const Offset(16, 16), 3.8, Paint()..color = Palette.text);
  }

  @override
  bool shouldRepaint(_EyePainter oldDelegate) => false;
}
