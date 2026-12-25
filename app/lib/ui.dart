/// Colours, theme and the small building blocks that all pages share.
library;

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

abstract final class Palette {
  static const background = Color(0xFF0A0C11);
  static const surface = Color(0xFF12151C);
  static const raised = Color(0xFF1A1E27);
  static const border = Color(0x17FFFFFF);
  static const text = Color(0xFFEEF0F6);
  static const muted = Color(0xFFA3ABBB);
  static const accent = Color(0xFF8B9DFF);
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

/// Heading of a section, with an optional explanation behind an info button.
class Heading extends StatelessWidget {
  const Heading(this.text, {super.key, this.info, this.style = const TextStyle(fontSize: 21, fontWeight: FontWeight.w700, letterSpacing: -0.3)});

  final String text;
  final List<(String, String)>? info;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Semantics(header: true, child: Text(text, style: style))),
      if (info != null)
        IconButton(
          tooltip: 'Erklärung zu $text',
          icon: const Icon(Icons.info_outline, color: Palette.muted),
          onPressed: () => showInfo(context, text, info!),
        ),
    ],
  );
}

Future<void> showInfo(BuildContext context, String title, List<(String, String)> parts) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: titleText),
        for (final (name, text) in parts)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text.rich(
              TextSpan(children: [if (name.isNotEmpty) TextSpan(text: '$name: ', style: const TextStyle(fontWeight: FontWeight.w700)), TextSpan(text: text)]),
              style: const TextStyle(fontSize: 15, height: 1.45),
            ),
          ),
      ],
    ),
  ),
);

/// Opens an address in the browser. Only https, also for addresses from downloaded data.
Future<void> openLink(BuildContext context, String url) async {
  final messenger = ScaffoldMessenger.of(context);
  final uri = Uri.tryParse(url);
  var opened = false;
  if (uri != null && uri.scheme == 'https') {
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Object {
      opened = false;
    }
  }
  if (!opened) messenger.showSnackBar(const SnackBar(content: Text('Der Link ließ sich nicht öffnen.')));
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
