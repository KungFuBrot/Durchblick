/// What people tell the app about themselves, and the language. Everything stays on the
/// phone; the personal part is only written down if they ask for it.
library;

import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'rules.dart';
import 'texts.dart';

class Trait {
  const Trait(this.key, this.icon, this.de, this.en);

  final String key, de, en;
  final IconData icon;
}

/// The keys are the groups in `affects` of the votes, see scripts/update.py.
const traits = [
  Trait('work', Icons.work_outline, 'Angestellt', 'Employed'),
  Trait('self', Icons.storefront_outlined, 'Selbstständig', 'Self-employed'),
  Trait('retired', Icons.elderly, 'In Rente', 'Retired'),
  Trait('jobless', Icons.support_outlined, 'Arbeitslos oder Grundsicherung', 'Unemployed or on income support'),
  Trait('study', Icons.school_outlined, 'Schule, Studium, Ausbildung', 'School, studies, training'),
  Trait('kids', Icons.family_restroom, 'Kinder', 'Children'),
  Trait('rent', Icons.apartment, 'Zur Miete', 'Renting'),
  Trait('own', Icons.cottage_outlined, 'Eigene Wohnung oder Haus', 'Home owner'),
  Trait('car', Icons.directions_car_outlined, 'Auto', 'Car'),
  Trait('insured', Icons.medical_services_outlined, 'Gesetzlich krankenversichert', 'Statutory health insurance'),
  Trait('care', Icons.accessible, 'Pflege', 'Care'),
  Trait('young', Icons.cake_outlined, 'Zwischen 16 und 25', 'Aged 16 to 25'),
  Trait('savings', Icons.savings_outlined, 'Geldanlagen, Erbe, Vermietung', 'Investments, inheritance, letting'),
  Trait('foreign', Icons.public, 'Ohne deutschen Pass', 'No German passport'),
  Trait('farm', Icons.agriculture_outlined, 'Landwirtschaft', 'Farming'),
];

/// What the entries in the benefits check say about the groups above.
Set<String> traitsOf(BenefitInput x) => {
  if (x.gross > 0 || x.partnerGross > 0) 'work',
  if (x.pension > 0 || x.ages.any((a) => a >= 67)) 'retired',
  if (x.situation.contains('unemployed') || x.recipient) 'jobless',
  if (x.situation.contains('student')) 'study',
  if (x.children.isNotEmpty || x.situation.contains('pregnant')) 'kids',
  if (x.housing == Housing.rent) 'rent',
  if (x.housing == Housing.own) 'own',
  if (x.situation.contains('care') || x.careLevel > 0) 'care',
  if (x.age <= 25) 'young',
};

class Profile extends ChangeNotifier {
  Profile({this.folder});

  /// Where the settings are kept; null in the browser preview.
  Directory? folder;

  Lang? _lang;
  Set<String> _traits = {};
  bool _remember = false;

  /// null: like the phone.
  Lang? get lang => _lang;
  Set<String> get chosen => _traits;
  bool get remember => _remember;

  Texts textsFor(Locale phone) => Texts(_lang ?? (phone.languageCode == 'de' ? Lang.de : Lang.en));

  File? get _file => folder == null ? null : File('${folder!.path}/settings.json');

  Future<void> load() async {
    try {
      final file = _file;
      if (file == null || !file.existsSync()) return;
      final json = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      _lang = Lang.values.asNameMap()[json['lang']];
      final saved = json['traits'];
      if (saved is List) {
        _remember = true;
        _traits = {for (final t in traits) if (saved.contains(t.key)) t.key};
      }
    } on Object catch (e) {
      debugPrint('settings: $e'); // damaged file: start with the defaults
    }
  }

  set lang(Lang? value) {
    _lang = value;
    _changed();
  }

  void toggle(String key) {
    _traits = _traits.contains(key) ? ({..._traits}..remove(key)) : {..._traits, key};
    _changed();
  }

  void addAll(Set<String> keys) {
    if (_traits.containsAll(keys)) return;
    _traits = {..._traits, ...keys};
    _changed();
  }

  void clear() {
    _traits = {};
    _changed();
  }

  set remember(bool value) {
    _remember = value;
    _changed();
  }

  void _changed() {
    notifyListeners();
    try {
      _file?.writeAsStringSync(jsonEncode({if (_lang != null) 'lang': _lang!.name, if (_remember) 'traits': _traits.toList()}), flush: true);
    } on FileSystemException catch (e) {
      debugPrint('settings: $e');
    }
  }
}
