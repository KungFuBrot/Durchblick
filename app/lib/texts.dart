/// Everything that depends on the language: texts, numbers, dates and names.
///
/// Texts stand where they are used, as pairs: `t('Suche', 'Search')`. So a missing
/// translation cannot happen, and both versions are always changed together.
library;

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoLocalizations, DefaultCupertinoLocalizations;
import 'package:material_ui/material_ui.dart';

enum Lang { de, en }

class Texts {
  const Texts(this.lang);

  final Lang lang;

  bool get german => lang == Lang.de;

  String call(String de, String en) => german ? de : en;

  // ---------------------------------------------------------------- numbers

  /// 1234.5 -> "1.234,5" or "1,234.5"
  String number(num value, [int digits = 0]) {
    final parts = value.abs().toStringAsFixed(digits).split('.');
    final whole = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => german ? '.' : ',');
    final text = parts.length > 1 ? '$whole${german ? ',' : '.'}${parts[1]}' : whole;
    return value < 0 && _notZero(text) ? '−$text' : text;
  }

  String signed(num value, [int digits = 1]) {
    final text = number(value, digits);
    if (!_notZero(text)) return '±$text';
    return value > 0 ? '+$text' : text;
  }

  static bool _notZero(String text) => text.contains(RegExp('[1-9]'));

  String get _percentSign => german ? '\u00a0%' : '%';
  String percent(num value, [int digits = 1]) => '${number(value, digits)}$_percentSign';
  String signedPercent(num value, [int digits = 1]) => '${signed(value, digits)}$_percentSign';

  /// Change in percent for axes: zero without a sign.
  String change(num value, [int digits = 0]) => value == 0 ? percent(0, 0) : signedPercent(value, digits);

  /// Whole euros, rounded like the website does.
  String euro(num value) => _money((value + 0.5).floor(), '€');
  String dollar(num value) => _money(value.round(), '\$');
  String _money(int value, String sign) => german ? '${number(value)}\u00a0$sign' : '$sign${number(value)}';

  /// Billions of euros -> "2.270 Mrd. €" or "€2,270 bn"; one digit more below 100
  String euroBillions(double value) {
    final amount = number(value, value.abs() < 100 ? 1 : 0);
    return german ? '$amount\u00a0Mrd.\u00a0€' : '€$amount\u00a0bn';
  }

  /// Billions of dollars -> "38,4 Bio. $" or "$38.4 tn"
  String dollarBillions(double value) {
    final large = value >= 1000;
    final amount = large ? number(value / 1000, 1) : number(value);
    return german ? '$amount\u00a0${large ? 'Bio.' : 'Mrd.'}\u00a0\$' : '\$$amount\u00a0${large ? 'tn' : 'bn'}';
  }

  // ---------------------------------------------------------------- dates

  static const _monthsDe = ['Januar', 'Februar', 'März', 'April', 'Mai', 'Juni', 'Juli', 'August', 'September', 'Oktober', 'November', 'Dezember'];
  static const _monthsEn = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

  String _month(String iso) => (german ? _monthsDe : _monthsEn)[int.parse(iso.substring(5, 7)) - 1];

  /// "2026-12-18" -> "18. Dezember 2026" or "18 December 2026"
  String longDate(String iso) => '${int.parse(iso.substring(8, 10))}${german ? '.' : ''} ${_month(iso)} ${iso.substring(0, 4)}';

  /// "2026-12-18" -> "18.12." or "18 Dec"
  String shortDate(String iso) =>
      german ? '${iso.substring(8, 10)}.${iso.substring(5, 7)}.' : '${int.parse(iso.substring(8, 10))} ${_month(iso).substring(0, 3)}';

  /// "2026-11" -> "November 2026"
  String monthName(String period) => '${_month(period)} ${period.substring(0, 4)}';

  /// "2026-Q3" -> "3. Quartal 2026" or "Q3 2026"
  String quarterName(String period) =>
      german ? '${period.substring(6)}. Quartal ${period.substring(0, 4)}' : 'Q${period.substring(6)} ${period.substring(0, 4)}';

  // ---------------------------------------------------------------- names from the data

  /// Names the data files only have in German. Unknown ones stay German.
  String name(String german) => this.german ? german : _names[german] ?? german;

  static const _names = {
    // parliamentary groups
    'Grüne': 'Greens', 'Die Linke': 'The Left', 'Fraktionslos': 'Independent',
    // topics of the votes
    'Arbeit und Beschäftigung': 'Work and employment',
    'Außenpolitik und internationale Beziehungen': 'Foreign policy',
    'Bildung und Erziehung': 'Education',
    'Bundestag': 'Bundestag',
    'Energie': 'Energy',
    'Europapolitik und Europäische Union': 'European Union',
    'Gesellschaftspolitik, soziale Gruppen': 'Society and social groups',
    'Gesundheit': 'Health',
    'Innere Sicherheit': 'Internal security',
    'Landwirtschaft und Ernährung': 'Agriculture and food',
    'Medien, Kommunikation und Informationstechnik': 'Media and information technology',
    'Migration und Aufenthaltsrecht': 'Migration and residence',
    'Politisches Leben, Parteien': 'Political life and parties',
    'Raumordnung, Bau- und Wohnungswesen': 'Building and housing',
    'Recht': 'Law',
    'Soziale Sicherung': 'Social security',
    'Sport, Freizeit und Tourismus': 'Sport, leisure and tourism',
    'Staat und Verwaltung': 'State and administration',
    'Umwelt': 'Environment',
    'Verkehr': 'Transport',
    'Verteidigung': 'Defence',
    'Wirtschaft': 'Economy',
    'Wissenschaft, Forschung und Technologie': 'Science and technology',
    'Öffentliche Finanzen, Steuern und Abgaben': 'Public finances and taxes',
    // committees and topics of the news
    'Wirtschaft und Energie': 'Economy and energy',
    'Wirtschaft, Energie': 'Economy and energy',
    'Forschung, Technologie, Raumfahrt und Technikfolgenabschätzung': 'Research and technology',
    'Haushalt': 'Budget',
    'Finanzen': 'Finance',
    'Inneres': 'Home affairs',
    'Auswärtiges': 'Foreign affairs',
    'Digitales und Staatsmodernisierung': 'Digital affairs',
    'Digitales, Staatsmodernisierung': 'Digital affairs',
    'Recht und Verbraucherschutz': 'Law and consumer protection',
    'Bildung, Familie, Senioren, Frauen und Jugend': 'Education and family',
    'Bildung, Familie': 'Education and family',
    'Umwelt, Klimaschutz, Naturschutz und nukleare Sicherheit': 'Environment and climate',
    'Wohnen, Stadtentwicklung, Bauwesen und Kommunen': 'Housing and building',
    'Bauwesen, Bau, Wohnen, Kommunen, Städtebau, Stadtentwicklung': 'Housing and building',
    'Bundestagsnachrichten': 'Bundestag news',
    // countries
    'Deutschland': 'Germany', 'Frankreich': 'France', 'Italien': 'Italy', 'Spanien': 'Spain', 'Polen': 'Poland',
    'Niederlande': 'Netherlands', 'Belgien': 'Belgium', 'Österreich': 'Austria', 'Schweden': 'Sweden', 'Dänemark': 'Denmark',
    'Finnland': 'Finland', 'Irland': 'Ireland', 'Portugal': 'Portugal', 'Griechenland': 'Greece', 'Tschechien': 'Czechia',
    'Rumänien': 'Romania', 'Ungarn': 'Hungary', 'Slowakei': 'Slovakia', 'Bulgarien': 'Bulgaria', 'Kroatien': 'Croatia',
    'Slowenien': 'Slovenia', 'Litauen': 'Lithuania', 'Lettland': 'Latvia', 'Estland': 'Estonia', 'Luxemburg': 'Luxembourg',
    'Zypern': 'Cyprus', 'Malta': 'Malta', 'USA': 'USA', 'Japan': 'Japan', 'China': 'China',
  };

  /// Whether [german] has a translation, for the tests.
  static bool knows(String german) => _names.containsKey(german);

  /// For sorting names: Ä like A, as in a dictionary.
  int compare(String a, String b) => _plain(name(a)).compareTo(_plain(name(b)));
  static String _plain(String s) =>
      s.toLowerCase().replaceAll('ä', 'a').replaceAll('ö', 'o').replaceAll('ü', 'u').replaceAll('ß', 'ss');

  // ---------------------------------------------------------------- access

  static Texts of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<TextsScope>()!.texts;
}

class TextsScope extends InheritedWidget {
  const TextsScope({super.key, required this.texts, required super.child});

  final Texts texts;

  @override
  bool updateShouldNotify(TextsScope old) => old.texts.lang != texts.lang;
}

/// German labels for the few texts that come from Flutter itself, mostly for screen readers.
class GermanLabels extends DefaultMaterialLocalizations {
  const GermanLabels();

  static const delegates = <LocalizationsDelegate<Object>>[_LabelsDelegate(), _CupertinoDelegate()];

  @override
  String get backButtonTooltip => 'Zurück';
  @override
  String get closeButtonTooltip => 'Schließen';
  @override
  String get closeButtonLabel => 'Schließen';
  @override
  String get cancelButtonLabel => 'Abbrechen';
  @override
  String get okButtonLabel => 'OK';
  @override
  String get copyButtonLabel => 'Kopieren';
  @override
  String get cutButtonLabel => 'Ausschneiden';
  @override
  String get pasteButtonLabel => 'Einfügen';
  @override
  String get selectAllButtonLabel => 'Alles auswählen';
  @override
  String get modalBarrierDismissLabel => 'Schließen';
  @override
  String get licensesPageTitle => 'Lizenzen';
  @override
  String get viewLicensesButtonLabel => 'Lizenzen ansehen';
  @override
  String get expandedIconTapHint => 'Zuklappen';
  @override
  String get collapsedIconTapHint => 'Aufklappen';
  @override
  String get refreshIndicatorSemanticLabel => 'Aktualisieren';
  @override
  String licensesPackageDetailText(int licenseCount) => licenseCount == 1 ? '1 Lizenz' : '$licenseCount Lizenzen';
  @override
  String tabLabel({required int tabIndex, required int tabCount}) => 'Tab $tabIndex von $tabCount';
}

class _LabelsDelegate extends LocalizationsDelegate<MaterialLocalizations> {
  const _LabelsDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'de';
  @override
  Future<MaterialLocalizations> load(Locale locale) async => const GermanLabels();
  @override
  bool shouldReload(_LabelsDelegate old) => false;
}

/// Flutter insists on these for every language; the app uses no such widgets itself.
class _CupertinoDelegate extends LocalizationsDelegate<CupertinoLocalizations> {
  const _CupertinoDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'de';
  @override
  Future<CupertinoLocalizations> load(Locale locale) => DefaultCupertinoLocalizations.load(locale);
  @override
  bool shouldReload(_CupertinoDelegate old) => false;
}
