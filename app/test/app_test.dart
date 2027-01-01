import 'dart:io';

import 'package:durchblick/charts.dart';
import 'package:durchblick/data.dart';
import 'package:durchblick/economy_page.dart';
import 'package:durchblick/main.dart';
import 'package:durchblick/parties_page.dart';
import 'package:durchblick/poll_page.dart';
import 'package:durchblick/profile.dart';
import 'package:durchblick/settings_page.dart';
import 'package:durchblick/texts.dart';
import 'package:durchblick/ui.dart';
import 'package:durchblick/work_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late AppData data;
  late Profile profile;
  late Directory folder;

  Future<void> start(WidgetTester tester, {Size size = const Size(360, 740), double text = 1, Lang lang = Lang.de}) async {
    tester.view
      ..physicalSize = size * 2
      ..devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.runAsync(() async {
      folder = Directory.systemTemp.createTempSync('durchblick');
      data = AppData(client: MockClient((_) async => http.Response('', 404)), folder: folder);
      profile = Profile(folder: folder)..lang = lang;
      await data.loadLocal();
    });
    addTearDown(() => folder.deleteSync(recursive: true));
    await tester.pumpWidget(DurchblickApp(data: data, profile: profile));
    await tester.pumpAndSettle();
  }

  Future<void> tab(WidgetTester tester, int index) async {
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.byType(NavigationDestination)).at(index));
    await tester.pumpAndSettle();
  }

  Future<void> tapOn(WidgetTester tester, Finder finder) async {
    await tester.pumpAndSettle(); // a focused field may still be scrolling into view
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> scroll(WidgetTester tester, [int steps = 5]) async {
    final list = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last;
    for (var i = 0; i < steps; i++) {
      await tester.drag(list, const Offset(0, -500), warnIfMissed: false);
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.widgetWithText(TextFormField, label);
  Future<void> enter(WidgetTester tester, String label, String value) async {
    await tester.ensureVisible(field(label));
    await tester.enterText(field(label), value);
  }

  // Overflowing or clipped layouts fail these tests by themselves. The test font is much
  // wider than the real one, so this is a strict check.
  for (final (size, text, lang) in [
    (const Size(360, 740), 1.0, Lang.de),
    (const Size(360, 740), 1.0, Lang.en),
    (const Size(320, 600), 1.5, Lang.de),
    (const Size(320, 600), 1.5, Lang.en),
    (const Size(740, 360), 1.0, Lang.de),
    (const Size(800, 1200), 1.0, Lang.de),
  ]) {
    testWidgets('all pages fit: ${size.width.round()} x ${size.height.round()}, text x$text, ${lang.name}', (tester) async {
      await start(tester, size: size, text: text, lang: lang);
      final t = Texts(lang);
      await scroll(tester);
      await tester.tap(find.byType(PollCard).hitTestable().first);
      await tester.pumpAndSettle();
      await scroll(tester);
      await back(tester);
      await tab(tester, 1);
      await tester.tap(find.descendant(of: find.byType(PartiesPage), matching: find.byType(InkWell)).hitTestable().first);
      await tester.pumpAndSettle();
      await scroll(tester);
      await back(tester);
      await tab(tester, 2);
      for (final name in [t('Wirtschaftswachstum', 'Economic growth'), t('Inflation', 'Inflation'), t('Löhne und Renten', 'Wages and pensions'), t('Unternehmen', 'Companies'), t('Arm und Reich', 'Rich and poor'), t('Rente und Generationen', 'Pensions and generations'), t('Arbeit', 'Work'), t('Staatshaushalt', 'State budget'), t('Wer zahlt welche Steuern?', 'Who pays which taxes?'), t('Staatsschulden', 'Government debt')]) {
        final list = find.descendant(of: find.byType(EconomyPage), matching: find.byType(Scrollable)).first;
        await tester.scrollUntilVisible(find.text(name), 100, scrollable: list);
        await tapOn(tester, find.text(name));
        for (var i = 0; i < 40 && find.text(t('Kurz erklärt', 'In short')).evaluate().isEmpty; i++) {
          await tester.drag(find.byType(ListView).last, const Offset(0, -150), warnIfMissed: false);
          await tester.pump();
        }
        expect(find.text(t('Kurz erklärt', 'In short')), findsWidgets, reason: name); // every chart is explained
        await scroll(tester);
        for (final view in [t('In Euro', 'In euros'), t('Dividenden', 'Dividends'), t('Vorstände', 'Boards'), 'DAX', t('Unternehmen', 'Companies'), t('Ausgaben', 'Spending'), t('Einnahmen', 'Revenue'), t('Seit 1970', 'Since 1970'), t('Zwei Sichten', 'Two views'), t('Ein Land', 'One country'), t('Zeit', 'Hours'), t('Berufe', 'Jobs'), t('Zukunft', 'Future'), 'IT', t('KI', 'AI')]) {
          final choice = find.descendant(of: find.byWidgetPredicate((w) => w is Choice), matching: find.text(view));
          await tester.drag(find.byType(ListView).last, const Offset(0, 9000));
          await tester.pumpAndSettle();
          if (choice.evaluate().isEmpty) continue;
          await tester.tap(choice);
          await tester.pumpAndSettle();
          await scroll(tester);
        }
        await back(tester);
      }
      await tab(tester, 3);
      await scroll(tester, 2);
      await tester.tap(find.byTooltip(t('Einstellungen', 'Settings')));
      await tester.pumpAndSettle();
      await scroll(tester, 3);
    });
  }

  testWidgets('search, filter, open a vote, go back', (tester) async {
    await start(tester, size: const Size(360, 1800));
    await tapOn(tester, find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'abschlagsfreie');
    await tester.pumpAndSettle();
    expect(find.text('1 Abstimmung'), findsOneWidget);
    await tapOn(tester, find.byType(PollCard));
    expect(find.text('Was bedeutet das im Alltag?'), findsOneWidget);
    await scroll(tester);
    expect(find.textContaining('Ein Ja im Bundestag war also ein Nein zum Antrag'), findsOneWidget);
    await back(tester);
    await tester.tap(find.byTooltip('Suche löschen'));
    await tester.tap(find.byTooltip('Filtern'));
    await tester.pumpAndSettle();
    await tapOn(tester, find.widgetWithText(ChoiceChip, 'Verkehr'));
    await tester.tap(find.text('${data.politics.search(topic: 'Verkehr').length} Abstimmungen zeigen'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(InputChip, 'Verkehr'), findsOneWidget);
    expect(find.text('${data.politics.search(topic: 'Verkehr').length} Abstimmungen'), findsOneWidget);
  });

  for (final size in const [Size(360, 740), Size(320, 600)]) {
    testWidgets('sheets can be closed next to them and show their button: ${size.width.round()} x ${size.height.round()}', (tester) async {
      await start(tester, size: size);
      await tester.tap(find.byTooltip('Filtern'));
      await tester.pumpAndSettle();
      expect(find.text('108 Abstimmungen zeigen').hitTestable(), findsOneWidget);
      await tester.tapAt(const Offset(100, 20)); // above the sheet
      await tester.pumpAndSettle();
      expect(find.text('108 Abstimmungen zeigen'), findsNothing);
      profile.addAll({'rent'});
      await tester.tap(find.text('Für mich'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ändern'));
      await tester.pumpAndSettle();
      expect(find.text('${data.politics.search(groups: {'rent'}).length} Abstimmungen zeigen').hitTestable(), findsOneWidget);
      await tester.tapAt(const Offset(100, 20));
      await tester.pumpAndSettle();
      expect(find.byType(FilterChip), findsNothing);
    });
  }

  testWidgets('for me: choose, see reasons and notes, forget', (tester) async {
    await start(tester, size: const Size(360, 1800));
    await tester.tap(find.text('Für mich'));
    await tester.pumpAndSettle();
    expect(find.byType(PollCard), findsNothing);
    for (final name in ['Zur Miete', 'Auto', 'Auto']) {
      await tester.tap(find.widgetWithText(FilterChip, name)); // several, one of them taken back
      await tester.pumpAndSettle();
    }
    expect(find.byType(PollCard), findsNothing);
    await tester.tap(find.text('${data.politics.search(groups: {'rent'}).length} Abstimmungen zeigen'));
    await tester.pumpAndSettle();
    expect(find.text('Deine Auswahl'), findsOneWidget);
    expect(find.text('Zur Miete'), findsWidgets);
    expect(find.textContaining('Der CO₂-Preis auf Benzin'), findsOneWidget); // the note
    expect(File('${folder.path}/settings.json').readAsStringSync(), isNot(contains('rent')));
    await tester.tap(find.text('Ändern'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    expect(File('${folder.path}/settings.json').readAsStringSync(), contains('rent'));
    await tester.tap(find.text('Auswahl löschen'));
    await tester.pumpAndSettle();
    expect(profile.chosen, isEmpty);
    expect(File('${folder.path}/settings.json').readAsStringSync(), isNot(contains('rent')));
  });

  testWidgets('parties by topic', (tester) async {
    await start(tester, size: const Size(360, 2400));
    await tab(tester, 1);
    expect(find.text('Nicht im Bundestag'), findsOneWidget);
    await tester.tap(find.text('Nach Thema'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Wohnen'));
    await tester.pumpAndSettle();
    for (final p in data.parties.list) {
      expect(find.text(p.points['housing']!), findsOneWidget);
    }
  });

  testWidgets('debt: choose countries, one country, ranking', (tester) async {
    await start(tester, size: const Size(360, 2400));
    await tab(tester, 2);
    await tapOn(tester, find.text('Staatsschulden'));
    await tapOn(tester, find.text('Länder wählen'));
    CheckboxListTile tile(String name) => tester.widget(find.widgetWithText(CheckboxListTile, name));
    expect(tile('Belgien').onChanged, null); // six are chosen already
    for (final name in ['Deutschland', 'Belgien']) {
      await tester.tap(find.widgetWithText(CheckboxListTile, name));
      await tester.pumpAndSettle();
    }
    expect((tile('Deutschland').value, tile('Belgien').value), (false, true));
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ein Land'));
    await tester.pumpAndSettle();
    await tapOn(tester, find.byType(DropdownButtonFormField<String>));
    await tester.tap(find.text('USA').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('Die USA hatten'), findsOneWidget);
    double first() => tester.widget<TrendChart>(find.byType(TrendChart)).series.last.values.nonNulls.first;
    final real = first();
    await tester.tap(find.text('Mit Inflation'));
    await tester.pumpAndSettle();
    expect(first(), lessThan(real * 0.7)); // prices were much lower in 2000
    await tester.tap(find.text('Rangliste'));
    await tester.pumpAndSettle();
    expect(find.text('30'), findsOneWidget);
    expect(find.text('31'), findsNothing); // the EU has no rank
    await tester.tap(find.text('Insgesamt'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Bio.'), findsWidgets);
  });

  testWidgets('budget: three measures, a group with its explanation and parts', (tester) async {
    await start(tester, size: const Size(360, 2600));
    await tab(tester, 2);
    await tapOn(tester, find.text('Staatshaushalt'));
    expect(find.textContaining('muss der Staat neue Schulden machen'), findsOneWidget);
    await tester.tap(find.descendant(of: find.byWidgetPredicate((w) => w is Choice), matching: find.text('Ausgaben')));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.chevron_right).hitTestable(), findsNWidgets(data.budget.spending.length));
    await tester.tap(find.text('In % vom BIP'));
    await tester.pumpAndSettle();
    await tapOn(tester, find.text('Verteidigung'));
    expect(find.textContaining('Bundeswehr und militärische Hilfe'), findsOneWidget);
    expect(find.text('Militärische Hilfe für andere Länder'), findsOneWidget);
    expect(find.textContaining('der Wirtschaftsleistung.'), findsWidgets);
  });

  testWidgets('taxes: values of the chosen group, one tax alone', (tester) async {
    await start(tester, size: const Size(360, 2600));
    await tab(tester, 2);
    await tapOn(tester, find.text('Wer zahlt welche Steuern?'));
    expect(find.text('5. Zehntel: 40,7\u00a0%'), findsOneWidget);
    final chart = find.byWidgetPredicate((w) => w is CustomPaint && w.size.height == 260);
    await tester.tapAt(tester.getTopLeft(chart) + const Offset(52, 100));
    await tester.pumpAndSettle();
    expect(find.text('Unterste 10 %: 28,9\u00a0%'), findsOneWidget);
    await tapOn(tester, find.byType(DropdownButtonFormField<String>));
    await tester.tap(find.text('Einkommen- und Unternehmensteuern').last);
    await tester.pumpAndSettle();
    expect(tester.widget<TrendChart>(find.byType(TrendChart)).series.single.values.last, 24.6);
  });

  testWidgets('wages and pensions: growth since 1970 and euros a month', (tester) async {
    await start(tester, size: const Size(360, 1600));
    await tab(tester, 2);
    await tapOn(tester, find.text('Löhne und Renten'));
    TrendChart chart() => tester.widget<TrendChart>(find.byType(TrendChart).first);
    List<String> lines() => [for (final s in chart().series) s.name];
    expect(lines(), ['Wirtschaft je Einwohner', 'Löhne', 'Renten']);
    expect(chart().periods.first, '1970');
    expect([for (final s in chart().series) s.values.first], everyElement(0)); // starts at zero, not at 100
    expect(chart().axisFormat(0, 0), '0\u00a0%');
    expect(chart().axisFormat(10, 0), '+10\u00a0%');
    await tester.tap(find.text('Je Erwerbstätigen'));
    await tester.pumpAndSettle();
    expect(chart().series.first.values.last, data.generations.perWorker.last - 100);
    expect(find.textContaining('ähnlich stark gewachsen'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, 9000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('In Euro'));
    await tester.pumpAndSettle();
    expect(lines(), ['Löhne', 'Renten']);
    expect(chart().fromZero, true);
    expect(find.textContaining('Ostdeutschland mitzählt'), findsOneWidget);
  });

  testWidgets('work: all views show the values of the data', (tester) async {
    await start(tester, size: const Size(360, 3000));
    await tab(tester, 2);
    await tapOn(tester, find.text('Arbeit'));
    TrendChart chart([int n = 0]) => tester.widget<TrendChart>(find.byType(TrendChart).at(n));
    List<String> lines([int n = 0]) => [for (final s in chart(n).series) s.name];
    Future<void> show(String view) async {
      await tester.drag(find.byType(ListView).last, const Offset(0, 9000));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byWidgetPredicate((w) => w is Choice), matching: find.text(view)));
      await tester.pumpAndSettle();
    }

    expect(lines(), ['Beschäftigte', 'Arbeitslose', 'Offene Stellen']);
    await tapOn(tester, find.text('Ohne Beschäftigte'));
    expect(lines(), ['Arbeitslose', 'Offene Stellen']);
    await tapOn(tester, find.text('In Prozent'));
    expect([for (final s in chart().series) s.values.first], everyElement(0));

    await show('Zeit');
    expect((chart().periods.first, chart().series.single.values.last), ('1970', data.work.hours.last));
    await tapOn(tester, find.text('Teilzeit'));
    expect(chart().series.single.values, data.work.partTimeShare);

    await show('Berufe');
    final parts = tester.widget<SplitBars>(find.byType(SplitBars)).rows.single.$2;
    expect(parts.reduce((a, b) => a + b), closeTo(100, 0.01));
    for (final group in jobGroups.values) {
      expect(find.text(group.$1), findsWidgets); // "IT" is a view as well
    }
    expect(data.work.automatable.keys.toSet(), jobGroups.keys.toSet());
    expect(find.textContaining(RegExp('^Automatisierbar  etwa'), findRichText: true), findsNWidgets(jobGroups.length));
    await tester.scrollUntilVisible(find.textContaining('Das heißt nicht, dass diese Stellen wegfallen'), 300, scrollable: find.descendant(of: find.byType(ListView).last, matching: find.byType(Scrollable)).first);

    await show('Zukunft');
    expect(chart().series.length, 4);
    expect(chart().series.first.values.last, null); // what is known ends where the estimates begin
    expect(find.textContaining('sinkt in allen drei Rechnungen'), findsOneWidget);
    expect(find.textContaining('Bisher'), findsNothing); // no empty readout for 2050

    await show('IT');
    expect(chart().series.first.values, data.software.months.values['unemployed']);
    await tapOn(tester, find.text('Arbeitslose je Stelle'));
    expect(lines(), ['Softwareentwicklung', 'Alle Berufe']);
    expect(lines(1).length, 4);
    Future<TrendChart> further(String label) async { // these stand below the part that is built at first
      final found = find.byWidgetPredicate((w) => w is TrendChart && w.label.contains(label));
      await tester.scrollUntilVisible(found, 300, scrollable: find.descendant(of: find.byType(ListView).last, matching: find.byType(Scrollable)).first);
      return tester.widget<TrendChart>(found);
    }

    final jobs = await further('bei OpenAI und Anthropic');
    expect([for (final s in jobs.series) s.name], ['OpenAI', 'Anthropic']);
    expect(jobs.series.last.values, data.aiJobs.months.values['anthropic']);
    expect((await further('mit KI begründen')).series.single.values, data.aiLayoffs.months.values['ai']);
    await tapOn(tester, find.text('Anteil an allen'));
    expect((await further('mit KI begründen')).series.single.values, data.aiLayoffs.shares);

    await show('KI');
    expect(chart().series.first.values, data.ai.tests.values['science']);
    expect(chart().series.last.values, everyElement(data.ai.experts));
    await tapOn(tester, find.widgetWithText(ChoiceChip, 'Länge der Aufgaben'));
    expect(find.textContaining('17,4 Std.', findRichText: true), findsWidgets);
    expect(find.textContaining('rund 36 Sekunden'), findsOneWidget);
  });

  testWidgets('events are named in the charts, but not where they say nothing', (tester) async {
    await start(tester, size: const Size(360, 2600));
    await tab(tester, 2);
    String spoken() => tester.widgetList<Semantics>(find.descendant(of: find.byType(TrendChart).first, matching: find.byType(Semantics))).map((s) => s.properties.label ?? '').firstWhere((l) => l.contains('diagramm'));
    await tapOn(tester, find.text('Löhne und Renten'));
    expect(spoken(), contains('Eingezeichnet: Agenda 2010, Finanzkrise, Corona.'));
    await back(tester);
    await tapOn(tester, find.text('Wirtschaftswachstum'));
    expect(spoken(), contains('Eingezeichnet: Corona.')); // the series begins in 2015
    await back(tester);
    await tapOn(tester, find.text('Rente und Generationen'));
    expect(spoken(), isNot(contains('Eingezeichnet')));
    await back(tester);
    await tapOn(tester, find.text('Staatsschulden'));
    expect(spoken(), contains('Eingezeichnet: Finanzkrise, Corona.')); // other countries had no Agenda 2010
  });

  testWidgets('work: no figure for jobs replaced by AI, and what is known instead', (tester) async {
    await start(tester, size: const Size(360, 2600));
    await tab(tester, 2);
    await tapOn(tester, find.text('Arbeit'));
    await tester.tap(find.text('KI'));
    await tester.pumpAndSettle();
    expect(find.text('Wie viele Jobs hat KI schon ersetzt?'), findsOneWidget);
    expect(find.textContaining('Eine verlässliche Zahl für Deutschland gibt es nicht'), findsOneWidget);
    expect(find.textContaining('IAB, Oktober 2026'), findsOneWidget);
    await scroll(tester);
    expect(find.text('Antwort der Bundesregierung'), findsOneWidget);
  });

  testWidgets('companies: costs, dividends, board pay, share prices', (tester) async {
    await start(tester, size: const Size(360, 1900));
    await tab(tester, 2);
    await tapOn(tester, find.text('Unternehmen'));
    TrendChart chart() => tester.widget<TrendChart>(find.byType(TrendChart).first);
    final costs = tester.widget<SplitBars>(find.byType(SplitBars)).rows.single.$2;
    expect(costs.reduce((a, b) => a + b), closeTo(100, 0.01));
    expect(costs, everyElement(greaterThan(0)));
    expect(chart().series.map((s) => s.name), contains('An Eigentümer'));
    expect(find.textContaining('Sie sind keine Kosten'), findsOneWidget);
    await tapOn(tester, find.descendant(of: find.byType(ChoiceChip), matching: find.text('In Euro')));
    expect(chart().series.first.values, data.companies.costs['purchases']);
    Future<void> show(String view) async {
      await tester.drag(find.byType(ListView).last, const Offset(0, 9000));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byWidgetPredicate((w) => w is Choice), matching: find.text(view)));
      await tester.pumpAndSettle();
    }

    await show('Dividenden');
    expect(chart().columns, true);
    expect(chart().series.single.values, data.companies.dividends);
    await show('Vorstände');
    expect(chart().series.single.values, contains(null)); // years without a figure stay empty
    expect(find.textContaining('Millionen\u00a0€, das ${data.companies.boardRatio.last!.round()}-Fache'), findsOneWidget);
    await show('DAX');
    expect(chart().periods.first, '1970');
    expect(find.text('Kurse sind Erwartungen'), findsOneWidget);
  });

  testWidgets('rich and poor: people and companies, wealth and income', (tester) async {
    await start(tester, size: const Size(360, 1900));
    await tab(tester, 2);
    await tapOn(tester, find.text('Arm und Reich'));
    SplitBars bars() => tester.widget<SplitBars>(find.byType(SplitBars));
    TrendChart chart() => tester.widget<TrendChart>(find.byType(TrendChart).first);
    for (final (name, values) in bars().rows) {
      expect(values.length, bars().groups.length, reason: name);
      expect(values.reduce((a, b) => a + b), closeTo(100, 0.3), reason: name);
    }
    expect(chart().series.first.values, data.inequality.wealth.top);
    await tapOn(tester, find.descendant(of: find.byType(ChoiceChip), matching: find.text('Einkommen')));
    expect(chart().series.first.values, data.inequality.income.top);
    await tester.drag(find.byType(ListView).last, const Offset(0, 9000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unternehmen'));
    await tester.pumpAndSettle();
    expect(bars().rows, hasLength(2));
    expect(find.textContaining('aller Gewinne'), findsOneWidget);
    expect(chart().series.map((s) => s.name), ['Klein und mittel', 'Groß']);
  });

  testWidgets('pensions: age limit, both views with their sources', (tester) async {
    await start(tester, size: const Size(360, 1900));
    await tab(tester, 2);
    await tapOn(tester, find.text('Rente und Generationen'));
    TrendChart chart() => tester.widget<TrendChart>(find.byType(TrendChart).first);
    expect(chart().periods.last, '2070');
    expect(chart().lastKnown, data.generations.lastKnown);
    final at65 = chart().series.first.values.last!;
    expect(find.textContaining('voraussichtlich ${at65.round()} sein'), findsOneWidget);
    await tester.tap(find.text('Rente ab 67'));
    await tester.pumpAndSettle();
    expect(chart().series.first.values.last!, lessThan(at65));
    await tester.tap(find.text('Zwei Sichten'));
    await tester.pumpAndSettle();
    expect(find.text('Es liegt an der Verteilung'), findsOneWidget);
    expect(find.text('Es liegt an der Alterung'), findsOneWidget);
    await scroll(tester);
    expect(find.byType(LinkButton), findsNWidgets(2));
  });

  testWidgets('benefits check for people who already get income support', (tester) async {
    await start(tester);
    await tab(tester, 3);
    await enter(tester, 'Dein Alter', '40');
    await tapOn(tester, find.text('Weiter'));
    await tapOn(tester, find.textContaining('Ich bekomme schon Grundsicherung'));
    await tapOn(tester, find.text('Weiter'));
    await enter(tester, 'Miete mit Nebenkosten', '450');
    await tapOn(tester, find.text('Weiter'));
    await tapOn(tester, find.text('Ergebnis zeigen'));
    final list = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last;
    for (final text in ['Weniger Zuzahlungen bei der Krankenkasse', 'Mehrbedarf', 'Sozialpass und Sozialticket', 'Bekommst du schon', 'Grundsicherungsgeld (früher Bürgergeld)']) {
      await tester.scrollUntilVisible(find.text(text), 120, scrollable: list);
    }
  });

  testWidgets('chart shows the value under the finger', (tester) async {
    await start(tester);
    await tab(tester, 2);
    await tapOn(tester, find.text('Löhne und Renten'));
    final chart = find.byWidgetPredicate((w) => w is CustomPaint && w.painter is ChartPainter).first;
    await tester.ensureVisible(chart);
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(tester.getTopLeft(chart) + const Offset(70, 100));
    await gesture.moveBy(const Offset(-25, 0));
    await gesture.moveBy(const Offset(-15, 0));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('1970'), findsOneWidget);
    expect(find.textContaining(RegExp(r'(^|\s)0\u00a0%'), findRichText: true), findsNWidgets(3));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('1970'), findsNothing);
  });

  testWidgets('benefits check: steps, errors, result, groups for "for me", clearing', (tester) async {
    await start(tester);
    await tab(tester, 3);
    await tapOn(tester, find.text('Weiter'));
    expect(find.text('15 bis 110'), findsOneWidget);
    await enter(tester, 'Dein Alter', '38');
    await tapOn(tester, find.text('Mit Partner/in'));
    await enter(tester, 'Alter Partner/in', '36');
    for (var i = 0; i < 3; i++) {
      await tapOn(tester, find.byTooltip('Ein Kind mehr'));
    }
    await tapOn(tester, find.byTooltip('Ein Kind weniger'));
    await enter(tester, 'Kind 1', '4');
    await enter(tester, 'Kind 2', '8');
    await tapOn(tester, find.text('Weiter'));
    expect(find.text('Schritt 2 von 4'), findsOneWidget);
    await tapOn(tester, find.text('Weiter'));
    await tapOn(tester, find.text('Weiter'));
    expect(find.textContaining('Bitte einen Betrag angeben'), findsOneWidget);
    await enter(tester, 'Miete mit Nebenkosten', '850');
    await enter(tester, 'Heizung', '120');
    await tapOn(tester, find.text('Weiter'));
    await enter(tester, 'Dein Lohn brutto', '2.700');
    await tapOn(tester, find.text('Ergebnis zeigen'));
    expect(find.text('Bitte auch den Nettolohn angeben'), findsOneWidget);
    await enter(tester, 'Dein Lohn netto', '2.080,00');
    await tapOn(tester, find.text('Ergebnis zeigen'));
    expect(find.text('grob 420\u00a0€ bis 550\u00a0€ im Monat'), findsOneWidget); // as on the website
    await tapOn(tester, find.text('Wohngeld'));
    expect(find.text('Dein Einkommen passt zu Haushaltsgröße und Wohnkosten.'), findsOneWidget);
    expect(profile.chosen, isEmpty); // nothing is passed on without a tap
    await tester.scrollUntilVisible(find.text('Für „Für mich“ übernehmen'), 300, scrollable: find.byType(Scrollable).last);
    await tapOn(tester, find.text('Für „Für mich“ übernehmen'));
    expect(profile.chosen, {'work', 'kids', 'rent'});
    await back(tester);
    await tester.binding.handlePopRoute(); // the phone's back button: one step back
    await tester.pumpAndSettle();
    expect(find.text('Schritt 3 von 4'), findsOneWidget);
    await tapOn(tester, find.text('Alles löschen'));
    expect(find.text('Schritt 1 von 4'), findsOneWidget);
    expect(tester.widget<TextFormField>(field('Dein Alter')).controller!.text, isEmpty);
    expect(find.text('Kind 1'), findsNothing);
    expect(folder.listSync().map((f) => f.path.split(RegExp(r'[/\\]')).last), ['settings.json']); // nothing else was saved
    expect(File('${folder.path}/settings.json').readAsStringSync(), '{"lang":"de"}');
  });

  for (final size in const [Size(360, 640), Size(640, 360)]) {
    testWidgets('typing with the keyboard open keeps the field: ${size.width.round()} x ${size.height.round()}', (tester) async {
      await start(tester, size: size);
      await tab(tester, 3);
      await tapOn(tester, field('Dein Alter'));
      tester.view.viewInsets = FakeViewPadding(bottom: size.height * 0.45 * 2);
      await tester.pumpAndSettle();
      expect(tester.testTextInput.hasAnyClients, true); // still connected to the keyboard
      tester.testTextInput.enterText('44');
      await tester.pumpAndSettle();
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(tester.widget<TextFormField>(field('Dein Alter')).controller!.text, '44');
    });
  }

  testWidgets('switching the language changes everything at once and keeps entries', (tester) async {
    await start(tester);
    await tab(tester, 3);
    await enter(tester, 'Dein Alter', '41');
    await tester.tap(find.byTooltip('Einstellungen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('Privacy'), findsOneWidget);
    await back(tester);
    expect(find.text('Step 1 of 4'), findsOneWidget);
    expect(tester.widget<TextFormField>(field('Your age')).controller!.text, '41');
    await tab(tester, 0);
    expect(find.text('108 votes'), findsOneWidget);
    expect(find.textContaining('Statutory pension insurance for members'), findsOneWidget);
    await tab(tester, 2);
    expect(find.descendant(of: find.byType(EconomyPage), matching: find.text('Economic growth')), findsOneWidget);
  });

  testWidgets('back leads to the first tab', (tester) async {
    await start(tester);
    await tab(tester, 2);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Abstimmungen'), findsOneWidget);
  });

  test('version matches pubspec.yaml', () {
    expect(File('pubspec.yaml').readAsStringSync(), contains('version: $appVersion+'));
    expect(File('../README.md').readAsStringSync(), contains('[Durchblick-$appVersion.apk](https://github.com/KungFuBrot/Durchblick/releases/download/v$appVersion/Durchblick-$appVersion.apk)'));
  });

  test('entered data has no way out: no storage, network or log in the check', () {
    for (final file in ['benefits_page.dart', 'rules.dart']) {
      final code = File('lib/$file').readAsStringSync().replaceAll(RegExp('//.*'), '');
      expect(code, isNot(matches(RegExp(r'dart:io|http\.|File\(|print\(|SharedPreferences|Clipboard'))), reason: file);
    }
  });
}
