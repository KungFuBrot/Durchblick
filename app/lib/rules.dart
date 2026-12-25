/// The benefits check: a port of public/js/rules.js, which is the original.
///
/// Pure functions without network or storage. test/rules_test.dart compares the results
/// with the website's for 600 households, word for word. Change rules.js first, then run
/// `node scripts/export_rules.mjs`, then adapt this file until the test passes.
library;

import 'dart:math' as math;

import 'format.dart';

enum Status { likely, maybe, unlikely }

enum Housing { rent, own, none }

class BenefitInput {
  const BenefitInput({
    required this.age,
    this.partnerAge,
    this.children = const [],
    this.situation = const {},
    this.maintenanceMissing = false,
    this.careLevel = 0,
    this.housing = Housing.rent,
    this.coldRent = 0,
    this.heating = 0,
    this.rentLevel = 0,
    this.gross = 0,
    this.net = 0,
    this.partnerGross = 0,
    this.partnerNet = 0,
    this.pension = 0,
    this.otherIncome = 0,
    this.assets = 0,
  });

  /// Used by the tests only.
  factory BenefitInput.fromJson(Map<String, dynamic> j) {
    double n(String key) => (j[key] as num).toDouble();
    return BenefitInput(
      age: j['age'] as int,
      partnerAge: j['partner'] as bool ? j['partnerAge'] as int : null,
      children: (j['children'] as List).cast<int>(),
      situation: (j['situation'] as List).cast<String>().toSet(),
      maintenanceMissing: j['maintenanceMissing'] as bool,
      careLevel: j['careLevel'] as int,
      housing: Housing.values.byName(j['housing'] as String),
      coldRent: n('coldRent'),
      heating: n('heating'),
      rentLevel: j['rentLevel'] as int,
      gross: n('gross'),
      net: n('net'),
      partnerGross: n('partnerGross'),
      partnerNet: n('partnerNet'),
      pension: n('pension'),
      otherIncome: n('otherIncome'),
      assets: n('assets'),
    );
  }

  final int age;

  /// null without a partner.
  final int? partnerAge;
  final List<int> children;

  /// unemployed, insured12, student, pregnant, disabled, care
  final Set<String> situation;
  final bool maintenanceMissing;
  final int careLevel;
  final Housing housing;
  final double coldRent, heating;

  /// 1-7, or 0 if unknown.
  final int rentLevel;
  final double gross, net, partnerGross, partnerNet, pension, otherIncome, assets;

  int get adults => partnerAge == null ? 1 : 2;
  int get members => adults + children.length;
  List<int> get minors => [for (final age in children) if (age < 18) age];
  List<int> get ages => [age, ?partnerAge];
  List<({double gross, double net})> get earners => [
    (gross: gross, net: math.min(net > 0 ? net : gross, gross)),
    if (partnerAge != null) (gross: partnerGross, net: math.min(partnerNet > 0 ? partnerNet : partnerGross, partnerGross)),
  ];
}

class Benefit {
  const Benefit(this.id, this.name, this.law, this.link, this.status, this.reasons, [this.amount = '']);

  final String id, name, law, link, amount;
  final Status status;
  final List<String> reasons;
}

double _sum(Iterable<double> list) => list.fold(0, (a, b) => a + b);

/// Rounds like JavaScript's Math.round.
int _round(double v) => (v + 0.5).floor();
String _euro(num v) => '${number(_round(v.toDouble()))}\u00a0€';
String _roughly(double v) => 'grob ${_euro(math.max(10, _round(v / 10) * 10))} im Monat';

const _retirementAge = 67;

class BenefitRules {
  BenefitRules(this._p);

  /// `params` of leistungen.json.
  final Map<String, dynamic> _p;

  String get asOf => _p['asOf'] as String;
  String get validFor => _p['validFor'] as String;
  double get minijob => _n(_housing['minijob']);

  static double _n(Object? v) => (v! as num).toDouble();
  static List<double> _list(Object? v) => [for (final x in v! as List) _n(x)];
  Map<String, dynamic> _map(String key) => _p[key] as Map<String, dynamic>;
  Map<String, dynamic> get _housing => _map('housing');
  double _rate(String key) => _n(_map('standardRate')[key]);

  /// § 11b (2) and (3) SGB II
  double earnedIncomeAllowance(double gross, {required bool hasMinorChild}) {
    if (gross <= 0) return 0;
    double part(double from, double to, double share) => math.max(0, math.min(gross, to) - from) * share;
    return math.min(gross, 100) + part(100, 520, 0.2) + part(520, 1000, 0.3) + part(1000, hasMinorChild ? 1500 : 1200, 0.1);
  }

  double _childRate(int age) => _rate(age >= 18 ? 'adultChild' : age >= 14 ? 'age14to17' : age >= 6 ? 'age6to13' : 'age0to5');

  double _singleParentExtra(BenefitInput x) {
    final minors = x.minors;
    if (x.adults != 1 || minors.isEmpty) return 0;
    final p = _map('singleParentExtra');
    final under16 = minors.where((a) => a < 16).length;
    final low = minors.any((a) => a < 7) || under16 == 2 || under16 == 3 ? _n(p['low']) : 0.0;
    return _rate('single') * math.min(_n(p['max']), math.max(low, minors.length * _n(p['perChild'])));
  }

  ({double rent, double adultNeeds, double total, double earned, double other, double income}) _needs(BenefitInput x) {
    final adult = _rate(x.adults == 2 ? 'partner' : 'single');
    final rent = x.coldRent + x.heating;
    var adultNeeds = adult * x.adults + _singleParentExtra(x);
    if (x.situation.contains('pregnant')) adultNeeds += _n(_p['pregnancyExtra']) * adult;
    final childNeeds = _sum(x.children.map((a) => _childRate(a) + _n(_p['childBonus'])));
    final hasMinor = x.minors.isNotEmpty;
    final earned = _sum(x.earners.map((e) => math.max(0, e.net - earnedIncomeAllowance(e.gross, hasMinorChild: hasMinor))));
    final other = math.max(0.0, x.pension + x.otherIncome - (earned > 0 ? 0 : 30));
    return (
      rent: rent,
      adultNeeds: adultNeeds,
      total: adultNeeds + childNeeds + rent,
      earned: earned,
      other: other,
      income: earned + other + x.children.length * _n(_p['childBenefit']),
    );
  }

  double _assetLimitSgb2(BenefitInput x) {
    final steps = (_p['assetsSgb2'] as List).map(_list).toList();
    return _sum([...x.ages, ...x.children].map((age) => steps.lastWhere((s) => age >= s[0])[1]));
  }

  /// § 19 WoGG for one rent level (0-6), before the minimum applies.
  double housingBenefit(BenefitInput x, int level) {
    final h = _housing;
    final n = math.min(8, x.members);
    double pick(List<double> list, double extra) => n <= 5 ? list[n - 1] : list[4] + (n - 5) * extra;
    final table = (h['maxRent'] as List).map(_list).toList();
    final maxRent = (n <= 5 ? table[n - 1][level] : table[4][level] + (n - 5) * _list(h['maxRentExtra'])[level]) +
        pick(_list(h['climate']), _n(h['climateExtra']));
    final rent = math.max(_list(h['minRent'])[n - 1],
        math.min(x.coldRent, maxRent) + pick(_list(h['heating']), _n(h['heatingExtra'])));

    final taxed = _sum(x.earners.map((e) => e.gross)) > _n(h['taxFrom']) * x.adults;
    final earned = _sum(x.earners.map((e) => e.gross <= minijob
        ? e.gross
        : math.max(0.0, e.gross - _n(h['workExpenses'])) * (taxed ? 0.7 : 0.8)));
    final pension = math.max(0.0, x.pension - _n(h['pensionExpenses'])) * 0.9;
    final single = x.adults == 1 && x.minors.isNotEmpty ? _n(h['singleParentAllowance']) : 0.0;
    final income = math.max(0.0, earned + pension + x.otherIncome - single);

    final y = math.max(income, _list(h['minIncome'])[n - 1]);
    final amount = 1.15 * (rent - (_list(h['a'])[n - 1] + _list(h['b'])[n - 1] * rent + _list(h['c'])[n - 1] * y) * y);
    return math.min(math.max(0, amount), rent);
  }

  List<Benefit> check(BenefitInput x) {
    final minors = x.minors;
    final allRetired = x.ages.every((age) => age >= _retirementAge);
    final anyRetired = x.ages.any((age) => age >= _retirementAge);
    final mixed = anyRetired && !allRetired;
    final nearRetirement = !anyRetired && x.ages.any((age) => age >= 65);
    final needs = _needs(x);
    final gap = needs.total - needs.income;
    final kids = x.children.length;

    // Wohngeld is needed first: it is one way out of Grundsicherung.
    final h = _housing;
    final housingMinimum = _n(h['minimum']);
    final levels = x.rentLevel > 0 ? [x.rentLevel - 1] : [0, 2, 6];
    final lowest = housingBenefit(x, levels.first);
    final highest = housingBenefit(x, levels.last);
    final housingAssets = math.min(_n(h['assetsMax']), _n(h['assetsFirst']) + (x.members - 1) * _n(h['assetsNext']));
    final housingOk = x.housing != Housing.none && x.coldRent > 0 && x.assets <= housingAssets;

    // Kinderzuschlag
    final ks = _map('childSupplement');
    final ksMax = _n(ks['max']);
    final grossIncome = _sum(x.earners.map((e) => e.gross)) + x.pension + x.otherIncome;
    final minIncome = _n(ks[x.adults == 2 ? 'minIncomeCouple' : 'minIncomeSingle']);
    final share = (x.adults == 2 ? const [1.0, 0.83, 0.71, 0.62, 0.55, 0.5] : const [1.0, 0.77, 0.63, 0.53, 0.46, 0.4])[math.min(5, kids)];
    final over = needs.earned + needs.other - (needs.adultNeeds + needs.rent * share);
    final fromEarnings = math.max(0.0, math.min(over, needs.earned));
    final supplement = math.max(0.0, kids * ksMax - fromEarnings * _n(ks['taper']) - math.max(0.0, over - fromEarnings));
    final supplementAssets = _n(ks['assetsFirst']) + (x.members - 1) * _n(ks['assetsNext']);
    final supplementOpen = kids > 0 && grossIncome >= minIncome && supplement > 0 && x.assets <= supplementAssets;

    // Unterhaltsvorschuss
    final am = _map('advanceMaintenance');
    final amMin = _n(am['minIncome']);
    final hasTeens = minors.any((age) => age >= 12);
    final advanceOpen = x.adults == 1 && minors.isNotEmpty && x.maintenanceMissing;
    final advance = !advanceOpen
        ? 0.0
        : _sum(minors.map((age) => age < 6
            ? _n(am['age0to5'])
            : age < 12
            ? _n(am['age6to11'])
            : grossIncome >= amMin
            ? _n(am['age12to17'])
            : 0));
    final gapAfterAdvance = gap - advance;

    final alternatives = (housingOk ? highest : 0) + (supplementOpen ? supplement : 0) + advance;
    final alternativesCover = alternatives > 0 && gap > 0 && gap <= alternatives;
    final needText = 'Dein Bedarf liegt bei etwa ${_euro(needs.total)}, dein anrechenbares Einkommen bei ${_euro(needs.income)}.';

    final results = [
      _basicIncome(x, allRetired: allRetired, mixed: mixed, gap: gap, gapAfterAdvance: gapAfterAdvance, advance: advance,
          alternativesCover: alternativesCover, needs: needs.total, income: needs.income, needText: needText),
      _oldAge(x, anyRetired: anyRetired, nearRetirement: nearRetirement, mixed: mixed, gap: gap, housingOk: housingOk,
          highest: highest, needs: needs.total, income: needs.income, needText: needText),
      _housingResult(x, limit: housingAssets, lowest: lowest, highest: highest, minimum: housingMinimum, gap: gap,
          alternativesCover: alternativesCover),
      _childBenefit(x),
      _childSupplement(x, grossIncome: grossIncome, minIncome: minIncome, assets: supplementAssets, supplement: supplement,
          over: over, taper: _n(ks['taper']), max: ksMax, gap: gap, alternatives: alternatives),
    ];
    Status of(String id) => results.firstWhere((r) => r.id == id).status;
    Status best(Iterable<Status> list) => list.contains(Status.likely)
        ? Status.likely
        : list.contains(Status.maybe)
        ? Status.maybe
        : Status.unlikely;

    // Bildung und Teilhabe
    final education = kids == 0 ? Status.unlikely : best(['grundsicherungsgeld', 'wohngeld', 'kinderzuschlag'].map(of));
    results.add(Benefit(
      'bildung-teilhabe', 'Bildung und Teilhabe', 'SGB II, § 28; BKGG, § 6b',
      'https://www.bmas.de/DE/Arbeit/Grundsicherung-fuer-Arbeitsuchende/Bildungspaket/bildungspaket.html', education,
      [
        kids == 0
            ? 'Das Bildungspaket ist für Kinder, Jugendliche und junge Erwachsene in Schule oder Kita.'
            : education == Status.unlikely
            ? 'Voraussetzung ist Grundsicherung, Wohngeld oder Kinderzuschlag.'
            : 'Wer Grundsicherung, Wohngeld oder Kinderzuschlag bekommt, erhält Zuschüsse für Schulbedarf, Ausflüge, Mittagessen, Nachhilfe und Vereine.',
      ],
    ));

    // Unterhaltsvorschuss
    results.add(Benefit(
      'unterhaltsvorschuss', 'Unterhaltsvorschuss', 'UhVorschG, §§ 1–2',
      'https://familienportal.de/familienportal/familienleistungen/unterhaltsvorschuss',
      !advanceOpen ? Status.unlikely : advance > 0 ? Status.likely : Status.maybe,
      [
        if (minors.isEmpty || x.adults != 1)
          'Unterhaltsvorschuss ist für Kinder von Alleinerziehenden.'
        else if (!x.maintenanceMissing)
          'Voraussetzung ist, dass der andere Elternteil keinen, zu wenig oder unregelmäßig Unterhalt zahlt.'
        else ...[
          'Der Staat springt ein, wenn der andere Elternteil nicht zahlt. Unterhalt, der doch kommt, wird abgezogen.',
          if (hasTeens && grossIncome < amMin)
            'Ab 12 Jahren sind bei Bezug von Grundsicherung mindestens ${_euro(amMin)} brutto Einkommen nötig.',
        ],
      ],
      advance > 0 ? 'bis zu ${_euro(advance)} im Monat' : '',
    ));

    results
      ..add(_parentalAllowance(x, grossIncome))
      ..add(_unemployment(x, allRetired: allRetired))
      ..add(_student(x))
      ..add(_care(x));

    // Rundfunkbeitrag: where housing benefit and child supplement come first, no notice will exempt.
    final fee = best([
      if (!(of('grundsicherungsgeld') == Status.maybe && alternativesCover)) of('grundsicherungsgeld'),
      of('grundsicherung-alter'),
      of('bafoeg'),
    ]);
    results.add(Benefit(
      'rundfunkbeitrag', 'Befreiung vom Rundfunkbeitrag', 'RBStV, § 4',
      'https://www.rundfunkbeitrag.de/buergerinnen-und-buerger/formulare/befreiung-oder-ermaessigung-beantragen', fee,
      [
        fee == Status.unlikely
            ? 'Befreit wird vor allem, wer Grundsicherung oder BAföG bekommt.'
            : 'Mit einem Bescheid über Grundsicherung oder BAföG kannst du dich befreien lassen. Wohngeld allein reicht nicht.',
      ],
    ));

    return [for (final status in Status.values) ...results.where((r) => r.status == status)];
  }

  Benefit _basicIncome(BenefitInput x, {required bool allRetired, required bool mixed, required double gap,
      required double gapAfterAdvance, required double advance, required bool alternativesCover, required double needs,
      required double income, required String needText}) {
    final reasons = <String>[];
    var status = Status.unlikely;
    var amount = '';
    final limit = _assetLimitSgb2(x);
    if (allRetired) {
      reasons.add('Diese Leistung gibt es nur bis zur Regelaltersgrenze. Danach ist die Grundsicherung im Alter zuständig.');
    } else if (x.situation.contains('disabled')) {
      status = gap > 0 ? Status.maybe : Status.unlikely;
      reasons.add('Bei dauerhaft voller Erwerbsminderung ist meist die Grundsicherung bei Erwerbsminderung zuständig.');
    } else if (gap <= 0) {
      reasons.add('Dein anrechenbares Einkommen (${_euro(income)}) deckt den Bedarf (${_euro(needs)}).');
      if (gap > -100) {
        status = Status.maybe;
        reasons.add('Es ist aber knapp. Eine genaue Berechnung kann anders ausfallen.');
      }
    } else if (x.assets > limit) {
      reasons
        ..add('Dein Vermögen liegt über den Freibeträgen von zusammen ${_euro(limit)}.')
        ..add('Auto, selbst genutzte Wohnung und Altersvorsorge zählen oft nicht mit.');
      status = x.assets > limit * 1.5 ? Status.unlikely : Status.maybe;
    } else {
      reasons.add(needText);
      if (x.situation.contains('student')) {
        status = Status.maybe;
        reasons.add('In Studium und Ausbildung gelten Ausschlüsse. Meist geht BAföG vor.');
      } else if (mixed) {
        status = Status.maybe;
        reasons.add('Bei euch ist eine Person über der Altersgrenze. Dann werden Grundsicherungsgeld und Grundsicherung im Alter getrennt berechnet.');
      } else if (alternativesCover) {
        status = Status.maybe;
        reasons.add('Wohngeld, Kinderzuschlag oder Unterhaltsvorschuss könnten die Lücke schließen. Sie gehen vor.');
      } else {
        status = gapAfterAdvance > 50 ? Status.likely : Status.maybe;
        amount = _roughly(gapAfterAdvance);
        if (advance > 0) reasons.add('Der mögliche Unterhaltsvorschuss ist im Betrag schon abgezogen.');
        reasons.add('Bei hoher Miete übernimmt das Jobcenter unter Umständen nur einen Teil.');
      }
    }
    return Benefit('grundsicherungsgeld', 'Grundsicherungsgeld (früher Bürgergeld)', 'SGB II, §§ 7–12, 20–22',
        'https://www.arbeitsagentur.de/grundsicherung', status, reasons, amount);
  }

  Benefit _oldAge(BenefitInput x, {required bool anyRetired, required bool nearRetirement, required bool mixed,
      required double gap, required bool housingOk, required double highest, required double needs, required double income,
      required String needText}) {
    final reasons = <String>[];
    var status = Status.unlikely;
    var amount = '';
    final p = _map('assetsSgb12');
    final disabled = x.situation.contains('disabled');
    final limit = x.adults * _n(p['adult']) + x.children.length * _n(p['child']);
    if (!(anyRetired || nearRetirement || disabled)) {
      reasons.add('Voraussetzung ist die Regelaltersgrenze oder eine dauerhafte volle Erwerbsminderung.');
    } else if (x.assets > limit) {
      reasons.add('Dein Vermögen liegt über der Grenze von ${_euro(limit)}.');
    } else if (gap > 0) {
      status = (nearRetirement && !disabled) || mixed ? Status.maybe : Status.likely;
      if (status == Status.likely) amount = _roughly(gap);
      reasons.add(needText);
      if (mixed) {
        reasons.add('Der Anspruch gilt nur für die Person, die die Altersgrenze erreicht hat.');
      } else if (status == Status.maybe) {
        reasons.add('Ob du die Altersgrenze schon erreicht hast, hängt vom Geburtsjahr ab.');
      }
      if (housingOk && gap <= highest) {
        status = Status.maybe;
        amount = '';
        reasons.add('Wohngeld könnte für dich reichen oder günstiger sein.');
      }
    } else {
      status = gap > -300 && x.pension > 0 ? Status.maybe : Status.unlikely;
      reasons.add('Dein Einkommen (${_euro(income)}) deckt den Bedarf (${_euro(needs)}).');
      if (status == Status.maybe) {
        reasons.add('Mit mindestens 33 Jahren Grundrentenzeiten bleibt ein Teil der Rente anrechnungsfrei. Dann kann doch ein Anspruch bestehen.');
      }
    }
    return Benefit('grundsicherung-alter', 'Grundsicherung im Alter und bei Erwerbsminderung', 'SGB XII, §§ 41–43, 82a, 90',
        'https://www.deutsche-rentenversicherung.de/DRV/DE/Rente/In-der-Rente/Grundsicherung/grundsicherung_node.html',
        status, reasons, amount);
  }

  Benefit _housingResult(BenefitInput x, {required double limit, required double lowest, required double highest,
      required double minimum, required double gap, required bool alternativesCover}) {
    final reasons = <String>[];
    var status = Status.unlikely;
    var amount = '';
    if (x.housing == Housing.none || x.coldRent <= 0) {
      reasons.add('Ohne eigene Wohnkosten gibt es kein Wohngeld.');
    } else if (x.assets > limit) {
      reasons.add('Dein Vermögen liegt über der Grenze von ${_euro(limit)}.');
    } else if (highest < minimum) {
      reasons.add('Dein Einkommen ist für deine Haushaltsgröße und Wohnkosten zu hoch.');
    } else if (gap > 0 && !alternativesCover) {
      status = Status.maybe;
      reasons
        ..add('Dein Einkommen reicht wahrscheinlich auch mit Wohngeld nicht zum Leben. Dann geht Grundsicherung vor.')
        ..add('Beides gleichzeitig ist nicht möglich.');
    } else if (x.situation.contains('student') && x.adults == 1 && x.children.isEmpty) {
      status = Status.maybe;
      reasons.add('Wer dem Grunde nach BAföG bekommen kann, ist allein lebend meist ausgeschlossen.');
    } else {
      status = lowest >= minimum ? Status.likely : Status.maybe;
      amount = lowest >= minimum && _round(highest) != _round(lowest)
          ? 'grob ${_euro(_round(lowest / 10) * 10)} bis ${_euro(_round(highest / 10) * 10)} im Monat'
          : status == Status.likely
          ? _roughly(highest)
          : '';
      reasons.add('Dein Einkommen passt zu Haushaltsgröße und Wohnkosten.');
      if (x.rentLevel == 0) reasons.add('Der Betrag hängt von der Mietenstufe deines Wohnorts ab.');
    }
    if (x.housing == Housing.own && status != Status.unlikely) {
      reasons.add('Für selbst genutztes Eigentum heißt die Leistung Lastenzuschuss.');
    }
    return Benefit('wohngeld', 'Wohngeld', 'WoGG, §§ 3–8, 12, 14–21',
        'https://www.bmwsb.bund.de/DE/wohnen/wohngeld/wohngeld_node.html', status, reasons, amount);
  }

  Benefit _childBenefit(BenefitInput x) {
    final minors = x.minors.length;
    return Benefit(
      'kindergeld', 'Kindergeld', 'EStG, §§ 62–78; BKGG', 'https://www.arbeitsagentur.de/familie-und-kinder/kindergeld',
      x.children.isEmpty ? Status.unlikely : minors > 0 ? Status.likely : Status.maybe,
      [
        if (x.children.isEmpty)
          'Kindergeld gibt es nur mit Kindern im Haushalt.'
        else ...[
          'Kindergeld gibt es unabhängig vom Einkommen.',
          if (x.children.length > minors)
            'Ab 18 Jahren nur in Ausbildung, Studium oder unter weiteren Bedingungen, höchstens bis 25.',
        ],
      ],
      minors > 0 ? '${_euro(minors * _n(_p['childBenefit']))} im Monat' : '',
    );
  }

  Benefit _childSupplement(BenefitInput x, {required double grossIncome, required double minIncome, required double assets,
      required double supplement, required double over, required double taper, required double max, required double gap,
      required double alternatives}) {
    final reasons = <String>[];
    var status = Status.unlikely;
    var amount = '';
    if (x.children.isEmpty) {
      reasons.add('Den Kinderzuschlag gibt es nur mit Kindern im Haushalt.');
    } else if (grossIncome < minIncome) {
      reasons.add('Nötig ist ein Mindesteinkommen von ${_euro(minIncome)} brutto im Monat.');
    } else if (x.assets > assets) {
      reasons.add('Dein Vermögen liegt über der Grenze von ${_euro(assets)}.');
    } else if (supplement <= 0) {
      reasons.add('Dein Einkommen ist für den Kinderzuschlag zu hoch.');
      if (over * taper < x.children.length * max * 1.15) {
        status = Status.maybe;
        reasons.add('Es ist aber knapp.');
      }
    } else if (gap > alternatives + 100) {
      status = Status.maybe;
      reasons.add('Auch mit Kinderzuschlag und Wohngeld bliebe wahrscheinlich eine Lücke. Dann geht Grundsicherung vor.');
    } else {
      status = supplement > 30 ? Status.likely : Status.maybe;
      amount = _roughly(supplement);
      reasons.add('Dein Einkommen liegt über dem Minimum und ist nicht zu hoch. Möglich sind bis zu ${_euro(max)} je Kind.');
    }
    return Benefit('kinderzuschlag', 'Kinderzuschlag', 'BKGG, § 6a',
        'https://www.arbeitsagentur.de/familie-und-kinder/kinderzuschlag-verstehen', status, reasons, amount);
  }

  Benefit _parentalAllowance(BenefitInput x, double grossIncome) {
    final p = _map('parentalAllowance');
    final baby = x.children.any((a) => a < 1);
    final toddler = x.children.any((a) => a >= 1 && a < 3);
    final expecting = x.situation.contains('pregnant');
    final rich = grossIncome * 12 > _n(p['incomeLimit']) * 1.15;
    final status = rich || !(baby || toddler || expecting)
        ? Status.unlikely
        : baby || expecting
        ? Status.likely
        : Status.maybe;
    final reasons = rich
        ? ['Über ${_euro(_n(p['incomeLimit']))} zu versteuerndem Jahreseinkommen gibt es kein Elterngeld.']
        : baby || expecting
        ? [
            '${expecting && !baby ? 'Nach der Geburt' : 'Für dein Baby'}: 65 bis 100 % des wegfallenden Nettoeinkommens, auch ohne vorherige Arbeit mindestens ${_euro(_n(p['min']))}.',
            'Es wird nur drei Monate rückwirkend gezahlt. Stelle den Antrag also bald nach der Geburt.',
          ]
        : [
            toddler
                ? 'Basiselterngeld gibt es bis zum 14. Lebensmonat, ElterngeldPlus unter Bedingungen bis zum 32.'
                : 'Elterngeld gibt es für Eltern von Babys und Kleinkindern.',
          ];
    return Benefit('elterngeld', 'Elterngeld', 'BEEG, §§ 1–4', 'https://familienportal.de/familienportal/familienleistungen/elterngeld',
        status, reasons, status == Status.likely ? '${_euro(_n(p['min']))} bis ${_euro(_n(p['max']))} im Monat' : '');
  }

  Benefit _unemployment(BenefitInput x, {required bool allRetired}) {
    var status = Status.unlikely;
    final List<String> reasons;
    if (!x.situation.contains('unemployed')) {
      reasons = ['Arbeitslosengeld setzt voraus, dass du arbeitslos bist oder es bald wirst.'];
    } else if (allRetired) {
      reasons = ['Ab der Regelaltersgrenze gibt es kein Arbeitslosengeld mehr.'];
    } else if (x.situation.contains('insured12')) {
      status = Status.likely;
      reasons = [
        'Du warst mindestens 12 der letzten 30 Monate versichert. Es gibt ${x.minors.isNotEmpty ? '67' : '60'}\u00a0% des pauschalierten Nettolohns.',
        'Melde dich spätestens am ersten Tag der Arbeitslosigkeit arbeitslos.',
      ];
    } else {
      status = Status.maybe;
      reasons = ['Nötig sind 12 Versicherungsmonate in den letzten 30 Monaten. Bei vielen kurzen Jobs reichen manchmal sechs.'];
    }
    return Benefit('arbeitslosengeld', 'Arbeitslosengeld', 'SGB III, §§ 136–151',
        'https://www.arbeitsagentur.de/arbeitslos-arbeit-finden/arbeitslosengeld', status, reasons);
  }

  Benefit _student(BenefitInput x) {
    final student = x.situation.contains('student');
    return Benefit('bafoeg', 'BAföG', 'BAföG, §§ 1–11', 'https://www.xn--bafg-7qa.de', student ? Status.maybe : Status.unlikely, [
      if (!student)
        'BAföG ist für Schule, Studium und manche Ausbildungen.'
      else if (x.age >= 45)
        'Zu Beginn der Ausbildung darfst du höchstens 44 Jahre alt gewesen sein. Es gibt Ausnahmen.'
      else ...[
        'Meist zählt auch das Einkommen deiner Eltern. Das fragt dieser Check nicht ab.',
        'Ein Antrag lohnt sich oft auch dann, wenn du unsicher bist.',
      ],
    ]);
  }

  Benefit _care(BenefitInput x) {
    final care = x.situation.contains('care');
    final amount = _map('careAllowance')['${x.careLevel}'];
    return Benefit(
      'pflege', 'Pflegegeld und Pflegeleistungen', 'SGB XI, §§ 14–15, 28a, 36–45b',
      'https://www.bundesgesundheitsministerium.de/themen/pflege.html',
      x.careLevel >= 2 ? Status.likely : x.careLevel == 1 || care ? Status.maybe : Status.unlikely,
      x.careLevel >= 2
          ? [
              'Pflegegeld gibt es, wenn Angehörige oder andere dich zu Hause pflegen.',
              'Stattdessen oder kombiniert sind Sachleistungen durch einen Pflegedienst möglich.',
            ]
          : [
              x.careLevel == 1
                  ? 'Bei Pflegegrad 1 gibt es kein Pflegegeld, aber Beratung, Hilfsmittel und Zuschüsse zum Umbau.'
                  : care
                  ? 'Beantrage einen Pflegegrad bei deiner Pflegekasse. Danach richten sich alle Leistungen.'
                  : 'Voraussetzung ist ein Pflegegrad.',
            ],
      amount == null ? '' : '${_euro(_n(amount))} Pflegegeld im Monat',
    );
  }
}
