import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'benefits_page.dart';
import 'data.dart';
import 'economy_page.dart';
import 'format.dart';
import 'politics_page.dart';
import 'ui.dart';

/// Must match `version` in pubspec.yaml; a test checks that.
const appVersion = '1.0.0';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Palette.surface,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  final data = AppData();
  await data.loadLocal();
  runApp(DurchblickApp(data: data));
}

class DurchblickApp extends StatelessWidget {
  const DurchblickApp({super.key, required this.data});

  final AppData data;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Durchblick',
    debugShowCheckedModeBanner: false,
    theme: appTheme(),
    home: HomePage(data: data),
  );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.data});

  final AppData data;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  static const _tabs = [
    ('Politik', Icons.how_to_vote_outlined, Icons.how_to_vote),
    ('Wirtschaft', Icons.show_chart, Icons.show_chart),
    ('Leistungen', Icons.volunteer_activism_outlined, Icons.volunteer_activism),
  ];

  final _pages = PageController();
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(widget.data.refreshIfOld());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pages.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(widget.data.refreshIfOld());
  }

  Future<void> _refresh() async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await widget.data.refresh() && mounted) {
      messenger.showSnackBar(const SnackBar(content: Text('Keine Verbindung. Du siehst die zuletzt geladenen Daten.')));
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _tab == 0, // back leads to the first tab before it leaves the app
    onPopInvokedWithResult: (popped, _) {
      if (!popped) _pages.jumpToPage(0);
    },
    child: Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(children: [const EyeMark(), const SizedBox(width: 10), Flexible(child: Text(_tab == 0 ? 'Durchblick' : _tabs[_tab].$1, overflow: TextOverflow.ellipsis))]),
        actions: [
          IconButton(
            tooltip: 'Über Durchblick',
            icon: const Icon(Icons.more_vert),
            onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => AboutPage(data: widget.data))),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: widget.data,
        builder: (context, _) => PageView(
          controller: _pages,
          onPageChanged: (i) {
            FocusScope.of(context).unfocus();
            setState(() => _tab = i);
          },
          children: [
            RefreshIndicator(onRefresh: _refresh, child: PoliticsPage(data: widget.data)),
            RefreshIndicator(onRefresh: _refresh, child: EconomyPage(data: widget.data)),
            BenefitsPage(data: widget.data),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => _pages.animateToPage(i, duration: const Duration(milliseconds: 250), curve: Curves.easeOut),
        destinations: [
          for (final (name, icon, selected) in _tabs) NavigationDestination(icon: Icon(icon), selectedIcon: Icon(selected), label: name),
        ],
      ),
    ),
  );
}

class AboutPage extends StatelessWidget {
  const AboutPage({super.key, required this.data});

  final AppData data;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Über Durchblick')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        const Row(children: [EyeMark(size: 44), SizedBox(width: 14), Expanded(child: Text('Durchblick $appVersion', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)))]),
        const SizedBox(height: 14),
        const Text(
          'Politik, Wirtschaft und Sozialleistungen in Deutschland, verständlich und ohne Wertung. Ein privates Projekt ohne Verbindung zu Parteien oder Behörden.',
          style: TextStyle(fontSize: 15.5, height: 1.5),
        ),
        const SizedBox(height: 18),
        const Text('Datenschutz', style: titleText),
        const SizedBox(height: 6),
        const Text(
          'Kein Konto, kein Tracking, keine Werbung. Die App lädt nur ihre Datendateien von der Durchblick-Website bei GitHub. Dabei sieht GitHub wie bei jedem '
          'Seitenaufruf die Internetadresse des Geräts. Angaben im Leistungs-Check werden weder gespeichert noch gesendet.',
          style: TextStyle(height: 1.5),
        ),
        const SizedBox(height: 18),
        const Text('Stand der Daten', style: titleText),
        const SizedBox(height: 6),
        Text(
          'Abstimmungen: ${longDate(data.politicsDate)}\nWirtschaft: ${longDate(data.economyDate)}\nLeistungsregeln: ${longDate(data.rules.asOf)}',
          style: const TextStyle(height: 1.6),
        ),
        const SizedBox(height: 18),
        const Text('Quellen', style: titleText),
        const LinkButton('abgeordnetenwatch.de (CC0)', 'https://www.abgeordnetenwatch.de/bundestag/21/abstimmungen'),
        const LinkButton('Deutscher Bundestag', 'https://www.bundestag.de'),
        const LinkButton('Eurostat', 'https://ec.europa.eu/eurostat'),
        const LinkButton('Internationaler Währungsfonds', 'https://data.imf.org'),
        const LinkButton('Bundesagentur für Arbeit, Statistik', 'https://statistik.arbeitsagentur.de'),
        const LinkButton('gesetze-im-internet.de', 'https://www.gesetze-im-internet.de'),
        const SizedBox(height: 14),
        const Text('Durchblick im Netz', style: titleText),
        const LinkButton('Website', '$siteUrl/'),
        const LinkButton('Neue Versionen und Quellcode', '$repoUrl/releases'),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
            onPressed: () => showLicensePage(context: context, applicationName: 'Durchblick', applicationVersion: appVersion),
            icon: const Icon(Icons.description_outlined, size: 18),
            label: const Text('Lizenzen der verwendeten Software'),
          ),
        ),
      ],
    ),
  );
}
