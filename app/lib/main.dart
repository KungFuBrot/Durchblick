import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'benefits_page.dart';
import 'data.dart';
import 'economy_page.dart';
import 'parties_page.dart';
import 'politics_page.dart';
import 'profile.dart';
import 'settings_page.dart';
import 'texts.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Palette.surface,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  final folder = kIsWeb ? null : await getApplicationSupportDirectory();
  final data = AppData(folder: folder);
  final profile = Profile(folder: folder);
  await Future.wait([data.loadLocal(), profile.load()]);
  runApp(DurchblickApp(data: data, profile: profile));
}

class DurchblickApp extends StatefulWidget {
  const DurchblickApp({super.key, required this.data, required this.profile});

  final AppData data;
  final Profile profile;

  @override
  State<DurchblickApp> createState() => _DurchblickAppState();
}

class _DurchblickAppState extends State<DurchblickApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeLocales(List<Locale>? locales) => setState(() {}); // the phone's language changed

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.profile,
    builder: (context, _) {
      final texts = widget.profile.textsFor(WidgetsBinding.instance.platformDispatcher.locale);
      return TextsScope(
        texts: texts,
        child: MaterialApp(
          title: 'Durchblick',
          debugShowCheckedModeBanner: false,
          theme: appTheme(),
          locale: Locale(texts.lang.name),
          supportedLocales: const [Locale('de'), Locale('en')],
          localizationsDelegates: GermanLabels.delegates,
          home: HomePage(data: widget.data, profile: widget.profile),
        ),
      );
    },
  );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.data, required this.profile});

  final AppData data;
  final Profile profile;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  final _pages = PageController();
  final _benefits = GlobalKey<BenefitsPageState>();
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
    final offline = Texts.of(context)('Keine Verbindung. Du siehst die zuletzt geladenen Daten.', 'No connection. You see the data loaded last.');
    if (!await widget.data.refresh() && mounted) messenger.showSnackBar(SnackBar(content: Text(offline)));
  }

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    final tabs = [
      (t('Politik', 'Politics'), Icons.how_to_vote_outlined, Icons.how_to_vote),
      (t('Parteien', 'Parties'), Icons.groups_outlined, Icons.groups),
      (t('Wirtschaft', 'Economy'), Icons.show_chart, Icons.show_chart),
      (t('Leistungen', 'Benefits'), Icons.volunteer_activism_outlined, Icons.volunteer_activism),
    ];
    return PopScope(
      canPop: _tab == 0, // back leads to the first tab before it leaves the app
      onPopInvokedWithResult: (popped, _) {
        if (popped || (_tab == 3 && (_benefits.currentState?.stepBack() ?? false))) return;
        _pages.jumpToPage(0);
      },
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 16,
          title: Row(children: [const EyeMark(), const SizedBox(width: 10), Flexible(child: Text(tabs[_tab].$1, overflow: TextOverflow.ellipsis))]),
          actions: [
            IconButton(
              tooltip: t('Einstellungen', 'Settings'),
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => SettingsPage(data: widget.data, profile: widget.profile))),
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
              RefreshIndicator(onRefresh: _refresh, child: PoliticsPage(data: widget.data, profile: widget.profile)),
              PartiesPage(data: widget.data),
              RefreshIndicator(onRefresh: _refresh, child: EconomyPage(data: widget.data)),
              BenefitsPage(key: _benefits, data: widget.data, profile: widget.profile),
            ],
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => _pages.animateToPage(i, duration: const Duration(milliseconds: 250), curve: Curves.easeOut),
          destinations: [
            for (final (name, icon, selected) in tabs) NavigationDestination(icon: Icon(icon), selectedIcon: Icon(selected), label: name),
          ],
        ),
      ),
    );
  }
}
