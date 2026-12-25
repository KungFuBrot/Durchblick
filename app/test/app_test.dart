import 'dart:io';

import 'package:durchblick/data.dart';
import 'package:durchblick/economy_page.dart';
import 'package:durchblick/main.dart';
import 'package:durchblick/politics_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late AppData data;
  late Directory folder;

  Future<void> start(WidgetTester tester, {Size size = const Size(360, 740), double text = 1}) async {
    tester.view
      ..physicalSize = size * 2
      ..devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.runAsync(() async {
      folder = Directory.systemTemp.createTempSync('durchblick');
      data = AppData(client: MockClient((_) async => http.Response('', 404)), folder: folder);
      await data.loadLocal();
    });
    addTearDown(() => folder.deleteSync(recursive: true));
    await tester.pumpWidget(DurchblickApp(data: data));
    await tester.pumpAndSettle();
  }

  Future<void> tab(WidgetTester tester, String name) async {
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(name)));
    await tester.pumpAndSettle();
  }

  Future<void> scrollThrough(WidgetTester tester, Finder list, int steps) async {
    for (var i = 0; i < steps; i++) {
      await tester.drag(list, const Offset(0, -500));
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.widgetWithText(TextFormField, label);

  Future<void> enter(WidgetTester tester, String label, String value) async {
    await tester.ensureVisible(field(label));
    await tester.enterText(field(label), value);
  }

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.pumpAndSettle(); // a focused field may still be scrolling into view
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  // Overflowing or clipped layouts fail these tests by themselves.
  for (final (size, text) in [(const Size(360, 740), 1.0), (const Size(320, 600), 1.5), (const Size(800, 1200), 1.0), (const Size(740, 360), 1.0)]) {
    testWidgets('all pages fit on ${size.width.round()} x ${size.height.round()}, text x$text', (tester) async {
      await start(tester, size: size, text: text);
      await scrollThrough(tester, find.byType(CustomScrollView), 12);
      await tab(tester, 'Wirtschaft');
      await scrollThrough(tester, find.descendant(of: find.byType(EconomyPage), matching: find.byType(Scrollable)).first, 12);
      await tab(tester, 'Leistungen');
      await scrollThrough(tester, find.byType(SingleChildScrollView), 6);
      await tester.tap(find.byTooltip('Über Durchblick'));
      await tester.pumpAndSettle();
      expect(find.text('Über Durchblick'), findsOneWidget);
      await scrollThrough(tester, find.byType(ListView).last, 4);
    });
  }

  testWidgets('search, open a vote, go back', (tester) async {
    await start(tester, size: const Size(360, 1800));
    await tapVisible(tester, find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'abschlagsfreien');
    await tester.pumpAndSettle();
    expect(find.text('1 Abstimmung'), findsOneWidget);
    await tapVisible(tester, find.byType(PollCard));
    expect(find.textContaining('Ein Ja im Bundestag war also ein Nein zum Antrag'), findsOneWidget);
    expect(find.text('Zusammen'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('1 Abstimmung'), findsOneWidget);
  });

  testWidgets('debt: choose countries, ranking, single country', (tester) async {
    await start(tester, size: const Size(360, 2400)); // tall, so that the lists are built completely
    await tab(tester, 'Wirtschaft');
    final list = find.descendant(of: find.byType(EconomyPage), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.text('Länder wählen'), 200, scrollable: list);
    await tapVisible(tester, find.text('Länder wählen'));
    CheckboxListTile tile(String name) => tester.widget(find.widgetWithText(CheckboxListTile, name, skipOffstage: false));
    expect(tile('Belgien').onChanged, null); // six are chosen already
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Deutschland'));
    await tester.pumpAndSettle();
    expect(tile('Deutschland').value, false);
    expect(tile('Belgien').onChanged, isNotNull);
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Belgien'));
    await tester.pumpAndSettle();
    expect(tile('Belgien').value, true);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Alle 30 Länder'));
    expect(find.text('Japan'), findsOneWidget);
    await tester.tap(find.text('Insgesamt'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Bio.'), findsWidgets);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byType(DropdownButtonFormField<String>), 200, scrollable: list);
    await tapVisible(tester, find.byType(DropdownButtonFormField<String>));
    await tester.tap(find.text('USA').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('Die USA hatten'), findsOneWidget);
  });

  testWidgets('chart shows the value under the finger', (tester) async {
    await start(tester);
    await tab(tester, 'Wirtschaft');
    final chart = find.descendant(of: find.byType(EconomyPage), matching: find.byWidgetPredicate((w) => w is CustomPaint && w.size.height == 230)).first;
    await tester.ensureVisible(chart);
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(tester.getTopLeft(chart) + const Offset(60, 100));
    await gesture.moveBy(const Offset(-30, 0));
    await gesture.moveBy(const Offset(-10, 0));
    await tester.pump();
    expect(find.text('Vier Quartale bis 4. Quartal 2015'), findsOneWidget);
    expect(find.text('100,0'), findsNWidgets(4));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('Vier Quartale bis 4. Quartal 2015'), findsNothing);
  });

  testWidgets('benefits check: errors, result, clearing', (tester) async {
    await start(tester);
    await tab(tester, 'Leistungen');
    await tapVisible(tester, find.text('Leistungen prüfen'));
    expect(find.text('15 bis 110'), findsOneWidget);
    await enter(tester, 'Dein Alter', '38');
    await tapVisible(tester, find.byType(SwitchListTile));
    await enter(tester, 'Alter Partner/in', '36');
    await tapVisible(tester, find.text('Kinder unter 25 im Haushalt'));
    await tester.tap(find.text('2').last);
    await tester.pumpAndSettle();
    await enter(tester, 'Kind 1', '4');
    await enter(tester, 'Kind 2', '8');
    await enter(tester, 'Miete mit Nebenkosten', '850');
    await enter(tester, 'Heizung', '120');
    await enter(tester, 'Dein Lohn brutto', '2.700');
    await tapVisible(tester, find.text('Leistungen prüfen'));
    expect(find.text('Bitte auch den Nettolohn angeben'), findsOneWidget);
    await enter(tester, 'Dein Lohn netto', '2.080,00');
    await tapVisible(tester, find.text('Leistungen prüfen'));
    expect(find.text('Deine Einschätzung'), findsOneWidget);
    expect(find.text('grob 420\u00a0€ bis 550\u00a0€ im Monat'), findsOneWidget); // as on the website
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Alles löschen'));
    expect(tester.widget<TextFormField>(field('Dein Alter')).controller!.text, isEmpty);
    expect(find.text('Kind 1'), findsNothing);
    expect(find.text('15 bis 110'), findsNothing);
    expect(folder.listSync(), isEmpty); // nothing was saved
  });

  testWidgets('back leads to the first tab', (tester) async {
    await start(tester);
    await tab(tester, 'Leistungen');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Gerade im Gespräch'), findsOneWidget);
  });

  test('version matches pubspec.yaml', () {
    expect(File('pubspec.yaml').readAsStringSync(), contains('version: $appVersion+'));
  });

  test('entered data has no way out: no storage, network or log in the check', () {
    for (final file in ['benefits_page.dart', 'rules.dart']) {
      final code = File('lib/$file').readAsStringSync().replaceAll(RegExp('//.*'), '');
      expect(code, isNot(matches(RegExp(r'dart:io|http\.|File\(|print\(|SharedPreferences|Clipboard'))), reason: file);
    }
  });
}
