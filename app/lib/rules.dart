/// The benefits check: a port of public/js/rules.js, which is the original.
///
/// Pure functions without network or storage. test/rules_test.dart compares the results
/// with the website's for 600 households, word for word in German. The English texts exist
/// only here; a test checks that they carry the same numbers. Change rules.js first, then run
/// `node scripts/export_rules.mjs`, then adapt this file until the test passes.
library;

import 'dart:math' as math;

import 'texts.dart';

/// `have`: already received.
enum Status { likely, maybe, have, unlikely }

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

  /// unemployed, insured12, recipient (of basic income support), student, pregnant, disabled, care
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
  bool get recipient => situation.contains('recipient');
  bool get allRetired => ages.every((age) => age >= _retirementAge);

  /// Basic income support under SGB XII (social welfare office) instead of SGB II (job centre).
  bool get sgb12 => allRetired || (situation.contains('disabled') && adults == 1);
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
const _retirementAge = 67;

class BenefitRules {
  BenefitRules(this._p);

  /// `params` of leistungen.json.
  final Map<String, dynamic> _p;

  List<Benefit> check(BenefitInput x, [Texts texts = const Texts(Lang.de)]) => _Check(_p, texts).run(x);

  String get asOf => _p['asOf'] as String;
  String get validFor => _p['validFor'] as String;
  double get minijob => _Check(_p, const Texts(Lang.de)).minijob;
}

class _Check {
  _Check(this._p, this.t);

  final Map<String, dynamic> _p;
  final Texts t;

  String _euro(double v) => t.euro(v);
  String _roughly(double v) {
    final amount = _euro(math.max(10, _round(v / 10) * 10).toDouble());
    return t('grob $amount im Monat', 'roughly $amount a month');
  }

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

  double _pregnancyExtra(BenefitInput x) =>
      x.situation.contains('pregnant') ? _n(_p['pregnancyExtra']) * _rate(x.adults == 2 ? 'partner' : 'single') : 0;

  String get _deducted => t('Es wird auf die Grundsicherung angerechnet.', 'It is counted against basic income support.');

  ({double rent, double adultNeeds, double total, double earned, double other, double income}) _needs(BenefitInput x) {
    final adult = _rate(x.adults == 2 ? 'partner' : 'single');
    final rent = x.coldRent + x.heating;
    final adultNeeds = adult * x.adults + _singleParentExtra(x) + _pregnancyExtra(x);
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

  List<Benefit> run(BenefitInput x) {
    final minors = x.minors;
    final allRetired = x.allRetired;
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
    final needText = t('Dein Bedarf liegt bei etwa ${_euro(needs.total)}, dein anrechenbares Einkommen bei ${_euro(needs.income)}.', 'You need about ${_euro(needs.total)}, and ${_euro(needs.income)} of your income counts.');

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
    final education = kids == 0
        ? Status.unlikely
        : x.recipient
        ? Status.likely
        : best(['grundsicherungsgeld', 'wohngeld', 'kinderzuschlag'].map(of));
    results.add(Benefit(
      'bildung-teilhabe', t('Bildung und Teilhabe', 'Education and participation (Bildung und Teilhabe)'), 'SGB II, § 28; BKGG, § 6b',
      'https://www.bmas.de/DE/Arbeit/Grundsicherung-fuer-Arbeitsuchende/Bildungspaket/bildungspaket.html', education,
      [
        kids == 0
            ? t('Das Bildungspaket ist für Kinder, Jugendliche und junge Erwachsene in Schule oder Kita.', 'The education package is for children, teenagers and young adults at school or in daycare.')
            : education == Status.unlikely
            ? t('Voraussetzung ist Grundsicherung, Wohngeld oder Kinderzuschlag.', 'You need basic income support, housing benefit or child supplement for this.')
            : t('Wer Grundsicherung, Wohngeld oder Kinderzuschlag bekommt, erhält Zuschüsse für Schulbedarf, Ausflüge, Mittagessen, Nachhilfe und Vereine.', 'People with basic income support, housing benefit or child supplement get help with school supplies, trips, lunches, tutoring and clubs.'),
      ],
    ));

    // Unterhaltsvorschuss
    results.add(Benefit(
      'unterhaltsvorschuss', t('Unterhaltsvorschuss', 'Advance maintenance payments (Unterhaltsvorschuss)'), 'UhVorschG, §§ 1–2',
      'https://familienportal.de/familienportal/familienleistungen/unterhaltsvorschuss',
      !advanceOpen ? Status.unlikely : advance > 0 ? Status.likely : Status.maybe,
      [
        if (minors.isEmpty || x.adults != 1)
          t('Unterhaltsvorschuss ist für Kinder von Alleinerziehenden.', 'Advance maintenance is for children of single parents.')
        else if (!x.maintenanceMissing)
          t('Voraussetzung ist, dass der andere Elternteil keinen, zu wenig oder unregelmäßig Unterhalt zahlt.', 'The other parent must be paying no maintenance, too little, or only irregularly.')
        else ...[
          t('Der Staat springt ein, wenn der andere Elternteil nicht zahlt. Unterhalt, der doch kommt, wird abgezogen.', 'The state steps in when the other parent does not pay. Maintenance that does arrive is deducted.'),
          if (hasTeens && grossIncome < amMin)
            t('Ab 12 Jahren sind bei Bezug von Grundsicherung mindestens ${_euro(amMin)} brutto Einkommen nötig.', 'From the age of 12, families on basic income support need at least ${_euro(amMin)} gross income.'),
          if (x.recipient) _deducted,
        ],
      ],
      advance > 0 ? t('bis zu ${_euro(advance)} im Monat', 'up to ${_euro(advance)} a month') : '',
    ));

    results
      ..add(_parentalAllowance(x, grossIncome))
      ..add(_unemployment(x, allRetired: allRetired))
      ..add(_student(x))
      ..add(_care(x));

    // Rundfunkbeitrag: where housing benefit and child supplement come first, no notice will exempt.
    final fee = x.recipient
        ? Status.likely
        : best([
            if (!(of('grundsicherungsgeld') == Status.maybe && alternativesCover)) of('grundsicherungsgeld'),
            of('grundsicherung-alter'),
            of('bafoeg'),
          ]);
    results.add(Benefit(
      'rundfunkbeitrag', t('Befreiung vom Rundfunkbeitrag', 'Exemption from the broadcasting fee (Rundfunkbeitrag)'), 'RBStV, § 4',
      'https://www.rundfunkbeitrag.de/buergerinnen-und-buerger/formulare/befreiung-oder-ermaessigung-beantragen', fee,
      [
        fee == Status.unlikely
            ? t('Befreit wird vor allem, wer Grundsicherung oder BAföG bekommt.', 'Mostly people with basic income support or student aid are exempt.')
            : t('Mit einem Bescheid über Grundsicherung oder BAföG kannst du dich befreien lassen. Wohngeld allein reicht nicht.', 'With an official notice for basic income support or student aid you can apply for an exemption. Housing benefit alone is not enough.'),
      ],
    ));

    if (x.recipient) results.addAll(_extrasForRecipients(x));
    return [for (final status in Status.values) ...results.where((r) => r.status == status)];
  }

  /// What people with basic income support often do not know. Only shown to them.
  List<Benefit> _extrasForRecipients(BenefitInput x) {
    final pregnant = x.situation.contains('pregnant');
    final single = _singleParentExtra(x);
    final extra = _pregnancyExtra(x) + single;
    final year = 12 * _rate('single');
    final copayment = _map('copayment');
    const office = 'https://www.arbeitsagentur.de/grundsicherung';
    return [
      Benefit('mehrbedarf', t('Mehrbedarf', 'Extra needs (Mehrbedarf)'), x.sgb12 ? 'SGB XII, § 30' : 'SGB II, § 21', office, extra > 0 ? Status.likely : Status.maybe, [
        if (pregnant) t('Ab der 13. Schwangerschaftswoche gibt es 17 % des Regelbedarfs zusätzlich.', 'From week 13 of a pregnancy you get an extra 17% of the standard rate.'),
        if (single > 0) t('Wer Kinder allein erzieht, bekommt einen Zuschlag. Er hängt von Zahl und Alter der Kinder ab.', 'Single parents get a supplement. It depends on the number and age of the children.'),
        t('Einen Zuschlag gibt es${extra > 0 ? ' auch' : ''}, wenn Boiler oder Durchlauferhitzer das Wasser erwärmen, und bei teurer Ernährung aus medizinischen Gründen.',
            'There is ${extra > 0 ? 'also ' : ''}a supplement if a boiler or instantaneous heater warms your water, and for an expensive diet for medical reasons.'),
        t('Sieh im Bescheid nach, ob dein Mehrbedarf schon enthalten ist.', 'Check in your official notice whether your extra needs are already included.'),
      ], extra > 0 ? _roughly(extra) : ''),
      Benefit('einmalige-hilfen', t('Erstausstattung und einmalige Hilfen', 'One-off help (Erstausstattung)'), x.sgb12 ? 'SGB XII, § 31' : 'SGB II, § 24', office, pregnant ? Status.likely : Status.maybe, [
        if (pregnant) t('Für Schwangerschaft und Geburt gibt es Geld für Kleidung und Babyausstattung.', 'For pregnancy and birth there is money for clothes and baby equipment.'),
        t('Extra bezahlt wird die erste Einrichtung einer Wohnung mit Haushaltsgeräten, zum Beispiel nach einer Trennung.', 'The first furnishing of a home with household appliances is paid for separately, for example after a separation.'),
        t('Stelle den Antrag, bevor du etwas kaufst.', 'Apply before you buy anything.'),
        t('Geht etwas Nötiges kaputt, ist ein Darlehen möglich.', 'If something you need breaks, a loan is possible.'),
      ]),
      Benefit('zuzahlungen', t('Weniger Zuzahlungen bei der Krankenkasse', 'Lower co-payments for health care (Zuzahlungen)'), 'SGB V, § 62', 'https://www.gesetze-im-internet.de/sgb_5/__62.html', Status.likely, [
        t('Gesetzlich Versicherte zahlen für Medikamente und Behandlungen zusammen höchstens ${_euro(year * _n(copayment['usual']))} im Jahr, bei schwerer chronischer Krankheit ${_euro(year * _n(copayment['chronic']))}. Das gilt für den ganzen Haushalt.',
            'With statutory health insurance you pay at most ${_euro(year * _n(copayment['usual']))} a year for medicines and treatment together, or ${_euro(year * _n(copayment['chronic']))} with a severe chronic illness. This covers the whole household.'),
        t('Sammle die Belege und beantrage bei deiner Krankenkasse die Befreiung.', 'Collect the receipts and apply to your health insurance fund for the exemption.'),
      ]),
      Benefit('sozialpass', t('Sozialpass und Sozialticket', 'Local discount cards (Sozialpass, Sozialticket)'), '', '', Status.maybe, [
        t('Viele Städte und Kreise bieten freiwillig günstigere Fahrkarten, Schwimmbäder, Büchereien und Kurse an. Frag dort nach.', 'Many towns and districts voluntarily offer cheaper tickets, swimming pools, libraries and courses. Ask them.'),
      ]),
    ];
  }

  Benefit _basicIncome(BenefitInput x, {required bool allRetired, required bool mixed, required double gap,
      required double gapAfterAdvance, required double advance, required bool alternativesCover, required double needs,
      required double income, required String needText}) {
    final reasons = <String>[];
    var status = Status.unlikely;
    var amount = '';
    final limit = _assetLimitSgb2(x);
    if (x.recipient && !x.sgb12) {
      status = Status.have;
      reasons
        ..add(gap > 0
            ? t('Nach deinen Angaben liegt der Bedarf bei etwa ${_euro(needs)}, das anrechenbare Einkommen bei ${_euro(income)}. Weicht dein Bescheid stark ab, lass ihn kostenlos prüfen.', 'From what you entered, you need about ${_euro(needs)}, and ${_euro(income)} of your income counts. If your official notice is very different, have it checked free of charge.')
            : t('Nach deinen Angaben deckt dein Einkommen den Bedarf. Dann passen Wohngeld oder Kinderzuschlag vielleicht besser.', 'From what you entered, your income covers your needs. Housing benefit or child supplement may then suit you better.'))
        ..add(t('Melde dem Jobcenter, wenn sich Einkommen, Miete oder Haushalt ändern.', 'Tell the job centre when your income, rent or household changes.'));
    } else if (allRetired) {
      reasons.add(t('Diese Leistung gibt es nur bis zur Regelaltersgrenze. Danach ist die Grundsicherung im Alter zuständig.', 'This benefit ends at the standard retirement age. After that, basic income support in old age applies.'));
    } else if (x.situation.contains('disabled')) {
      status = gap > 0 && !x.recipient ? Status.maybe : Status.unlikely;
      reasons.add(t('Bei dauerhaft voller Erwerbsminderung ist meist die Grundsicherung bei Erwerbsminderung zuständig.', 'With a permanent full reduction in earning capacity, the separate basic income support for that case usually applies.'));
    } else if (gap <= 0) {
      reasons.add(t('Dein anrechenbares Einkommen (${_euro(income)}) deckt den Bedarf (${_euro(needs)}).', 'Your countable income (${_euro(income)}) covers your needs (${_euro(needs)}).'));
      if (gap > -100) {
        status = Status.maybe;
        reasons.add(t('Es ist aber knapp. Eine genaue Berechnung kann anders ausfallen.', 'It is close, though. An exact calculation may turn out differently.'));
      }
    } else if (x.assets > limit) {
      reasons
        ..add(t('Dein Vermögen liegt über den Freibeträgen von zusammen ${_euro(limit)}.', 'Your savings are above the total allowance of ${_euro(limit)}.'))
        ..add(t('Auto, selbst genutzte Wohnung und Altersvorsorge zählen oft nicht mit.', 'A car, the home you live in and retirement savings often do not count.'));
      status = x.assets > limit * 1.5 ? Status.unlikely : Status.maybe;
    } else {
      reasons.add(needText);
      if (x.situation.contains('student')) {
        status = Status.maybe;
        reasons.add(t('In Studium und Ausbildung gelten Ausschlüsse. Meist geht BAföG vor.', 'Students and trainees are often excluded. Student aid (BAföG) usually comes first.'));
      } else if (mixed) {
        status = Status.maybe;
        reasons.add(t('Bei euch ist eine Person über der Altersgrenze. Dann werden Grundsicherungsgeld und Grundsicherung im Alter getrennt berechnet.', 'One of you is above the retirement age. The two kinds of basic income support are then calculated separately.'));
      } else if (alternativesCover) {
        status = Status.maybe;
        reasons.add(t('Wohngeld, Kinderzuschlag oder Unterhaltsvorschuss könnten die Lücke schließen. Sie gehen vor.', 'Housing benefit, child supplement or advance maintenance could close the gap. They come first.'));
      } else {
        status = gapAfterAdvance > 50 ? Status.likely : Status.maybe;
        amount = _roughly(gapAfterAdvance);
        if (advance > 0) reasons.add(t('Der mögliche Unterhaltsvorschuss ist im Betrag schon abgezogen.', 'Possible advance maintenance is already deducted from this amount.'));
        reasons.add(t('Bei hoher Miete übernimmt das Jobcenter unter Umständen nur einen Teil.', 'If your rent is high, the job centre may only cover part of it.'));
      }
    }
    return Benefit('grundsicherungsgeld', t('Grundsicherungsgeld (früher Bürgergeld)', 'Basic income support (Grundsicherungsgeld, formerly Bürgergeld)'), 'SGB II, §§ 7–12, 20–22',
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
    if (x.recipient && x.sgb12) {
      status = Status.have;
      reasons.add(t('Ab der Regelaltersgrenze und bei dauerhaft voller Erwerbsminderung ist das Sozialamt zuständig, nicht das Jobcenter.', 'From the standard retirement age, and with a permanent full reduction in earning capacity, the social welfare office is responsible, not the job centre.'));
    } else if (!(anyRetired || nearRetirement || disabled)) {
      reasons.add(t('Voraussetzung ist die Regelaltersgrenze oder eine dauerhafte volle Erwerbsminderung.', 'You must have reached the standard retirement age or have a permanent full reduction in earning capacity.'));
    } else if (x.assets > limit) {
      reasons.add(t('Dein Vermögen liegt über der Grenze von ${_euro(limit)}.', 'Your savings are above the limit of ${_euro(limit)}.'));
    } else if (gap > 0) {
      status = (nearRetirement && !disabled) || mixed ? Status.maybe : Status.likely;
      if (status == Status.likely) amount = _roughly(gap);
      reasons.add(needText);
      if (mixed) {
        reasons.add(t('Der Anspruch gilt nur für die Person, die die Altersgrenze erreicht hat.', 'Only the person who has reached the retirement age is entitled.'));
      } else if (status == Status.maybe) {
        reasons.add(t('Ob du die Altersgrenze schon erreicht hast, hängt vom Geburtsjahr ab.', 'Whether you have already reached the retirement age depends on your year of birth.'));
      }
      if (housingOk && gap <= highest) {
        status = Status.maybe;
        amount = '';
        reasons.add(t('Wohngeld könnte für dich reichen oder günstiger sein.', 'Housing benefit could be enough or better for you.'));
      }
    } else {
      status = gap > -300 && x.pension > 0 ? Status.maybe : Status.unlikely;
      reasons.add(t('Dein Einkommen (${_euro(income)}) deckt den Bedarf (${_euro(needs)}).', 'Your income (${_euro(income)}) covers your needs (${_euro(needs)}).'));
      if (status == Status.maybe) {
        reasons.add(t('Mit mindestens 33 Jahren Grundrentenzeiten bleibt ein Teil der Rente anrechnungsfrei. Dann kann doch ein Anspruch bestehen.', 'With at least 33 years that count towards the basic pension, part of your pension is not counted. You may then be entitled after all.'));
      }
    }
    return Benefit('grundsicherung-alter', t('Grundsicherung im Alter und bei Erwerbsminderung', 'Basic income support in old age (Grundsicherung im Alter)'), 'SGB XII, §§ 41–43, 82a, 90',
        'https://www.deutsche-rentenversicherung.de/DRV/DE/Rente/In-der-Rente/Grundsicherung/grundsicherung_node.html',
        status, reasons, amount);
  }

  Benefit _housingResult(BenefitInput x, {required double limit, required double lowest, required double highest,
      required double minimum, required double gap, required bool alternativesCover}) {
    final reasons = <String>[];
    var status = Status.unlikely;
    var amount = '';
    if (x.housing == Housing.none || x.coldRent <= 0) {
      reasons.add(t('Ohne eigene Wohnkosten gibt es kein Wohngeld.', 'Without housing costs of your own there is no housing benefit.'));
    } else if (x.assets > limit) {
      reasons.add(t('Dein Vermögen liegt über der Grenze von ${_euro(limit)}.', 'Your savings are above the limit of ${_euro(limit)}.'));
    } else if (highest < minimum) {
      reasons.add(t('Dein Einkommen ist für deine Haushaltsgröße und Wohnkosten zu hoch.', 'Your income is too high for the size of your household and your housing costs.'));
    } else if (x.recipient && gap > 0 && !alternativesCover) {
      reasons.add(t('Wer Grundsicherung mit Wohnkosten bekommt, ist vom Wohngeld ausgeschlossen.', 'People whose basic income support includes housing costs cannot get housing benefit.'));
    } else if (x.recipient) {
      status = Status.maybe;
      reasons
        ..add(t('Beides gleichzeitig ist nicht möglich. Nach deinen Angaben könnte Wohngeld die Grundsicherung aber ersetzen.', 'You cannot get both at the same time. From what you entered, housing benefit could replace basic income support, though.'))
        ..add(t('Lass dir beides ausrechnen, bevor du wechselst.', 'Have both calculated before you switch.'));
    } else if (gap > 0 && !alternativesCover) {
      status = Status.maybe;
      reasons
        ..add(t('Dein Einkommen reicht wahrscheinlich auch mit Wohngeld nicht zum Leben. Dann geht Grundsicherung vor.', 'Your income is probably not enough to live on even with housing benefit. Basic income support then comes first.'))
        ..add(t('Beides gleichzeitig ist nicht möglich.', 'You cannot get both at the same time.'));
    } else if (x.situation.contains('student') && x.adults == 1 && x.children.isEmpty) {
      status = Status.maybe;
      reasons.add(t('Wer dem Grunde nach BAföG bekommen kann, ist allein lebend meist ausgeschlossen.', 'People living alone who could get student aid (BAföG) in principle are usually excluded.'));
    } else {
      status = lowest >= minimum ? Status.likely : Status.maybe;
      amount = lowest >= minimum && _round(highest) != _round(lowest)
          ? t('grob ${_euro(_round(lowest / 10) * 10.0)} bis ${_euro(_round(highest / 10) * 10.0)} im Monat', 'roughly ${_euro(_round(lowest / 10) * 10.0)} to ${_euro(_round(highest / 10) * 10.0)} a month')
          : status == Status.likely
          ? _roughly(highest)
          : '';
      reasons.add(t('Dein Einkommen passt zu Haushaltsgröße und Wohnkosten.', 'Your income fits the size of your household and your housing costs.'));
      if (x.rentLevel == 0) reasons.add(t('Der Betrag hängt von der Mietenstufe deines Wohnorts ab.', 'The amount depends on the rent level (Mietenstufe) of your town.'));
    }
    if (x.housing == Housing.own && status != Status.unlikely) {
      reasons.add(t('Für selbst genutztes Eigentum heißt die Leistung Lastenzuschuss.', 'For a home you own and live in, the benefit is called Lastenzuschuss.'));
    }
    return Benefit('wohngeld', t('Wohngeld', 'Housing benefit (Wohngeld)'), 'WoGG, §§ 3–8, 12, 14–21',
        'https://www.bmwsb.bund.de/DE/wohnen/wohngeld/wohngeld_node.html', status, reasons, amount);
  }

  Benefit _childBenefit(BenefitInput x) {
    final minors = x.minors.length;
    return Benefit(
      'kindergeld', t('Kindergeld', 'Child benefit (Kindergeld)'), 'EStG, §§ 62–78; BKGG', 'https://www.arbeitsagentur.de/familie-und-kinder/kindergeld',
      x.children.isEmpty ? Status.unlikely : minors > 0 ? Status.likely : Status.maybe,
      [
        if (x.children.isEmpty)
          t('Kindergeld gibt es nur mit Kindern im Haushalt.', 'Child benefit is only for households with children.')
        else ...[
          t('Kindergeld gibt es unabhängig vom Einkommen.', 'Child benefit does not depend on your income.'),
          if (x.children.length > minors)
            t('Ab 18 Jahren nur in Ausbildung, Studium oder unter weiteren Bedingungen, höchstens bis 25.', 'From 18 only during training, studies or under further conditions, until 25 at the latest.'),
          if (x.recipient) _deducted,
        ],
      ],
      minors > 0 ? t('${_euro(minors * _n(_p['childBenefit']))} im Monat', '${_euro(minors * _n(_p['childBenefit']))} a month') : '',
    );
  }

  Benefit _childSupplement(BenefitInput x, {required double grossIncome, required double minIncome, required double assets,
      required double supplement, required double over, required double taper, required double max, required double gap,
      required double alternatives}) {
    final reasons = <String>[];
    var status = Status.unlikely;
    var amount = '';
    if (x.children.isEmpty) {
      reasons.add(t('Den Kinderzuschlag gibt es nur mit Kindern im Haushalt.', 'Child supplement is only for households with children.'));
    } else if (grossIncome < minIncome) {
      reasons.add(t('Nötig ist ein Mindesteinkommen von ${_euro(minIncome)} brutto im Monat.', 'You need a minimum income of ${_euro(minIncome)} gross a month.'));
    } else if (x.assets > assets) {
      reasons.add(t('Dein Vermögen liegt über der Grenze von ${_euro(assets)}.', 'Your savings are above the limit of ${_euro(assets)}.'));
    } else if (supplement <= 0) {
      reasons.add(t('Dein Einkommen ist für den Kinderzuschlag zu hoch.', 'Your income is too high for child supplement.'));
      if (over * taper < x.children.length * max * 1.15) {
        status = Status.maybe;
        reasons.add(t('Es ist aber knapp.', 'It is close, though.'));
      }
    } else if (x.recipient && gap > alternatives + 100) {
      reasons.add(t('Kinderzuschlag gibt es nur, wenn damit keine Grundsicherung mehr nötig ist.', 'You only get child supplement if you then no longer need basic income support.'));
    } else if (gap > alternatives + 100) {
      status = Status.maybe;
      reasons.add(t('Auch mit Kinderzuschlag und Wohngeld bliebe wahrscheinlich eine Lücke. Dann geht Grundsicherung vor.', 'Even with child supplement and housing benefit there would probably be a gap. Basic income support then comes first.'));
    } else {
      status = supplement > 30 ? Status.likely : Status.maybe;
      amount = _roughly(supplement);
      reasons.add(t('Dein Einkommen liegt über dem Minimum und ist nicht zu hoch. Möglich sind bis zu ${_euro(max)} je Kind.', 'Your income is above the minimum and not too high. Up to ${_euro(max)} per child is possible.'));
      if (x.recipient) reasons.add(t('Beides gleichzeitig ist nicht möglich. Kinderzuschlag und Wohngeld können die Grundsicherung aber ersetzen.', 'You cannot get both at the same time. But child supplement and housing benefit can replace basic income support.'));
    }
    return Benefit('kinderzuschlag', t('Kinderzuschlag', 'Child supplement (Kinderzuschlag)'), 'BKGG, § 6a',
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
        ? [t('Über ${_euro(_n(p['incomeLimit']))} zu versteuerndem Jahreseinkommen gibt es kein Elterngeld.', 'There is no parental allowance above a taxable income of ${_euro(_n(p['incomeLimit']))} a year.')]
        : baby || expecting
        ? [
            t('${expecting && !baby ? 'Nach der Geburt' : 'Für dein Baby'}: 65 bis 100 % des wegfallenden Nettoeinkommens, auch ohne vorherige Arbeit mindestens ${_euro(_n(p['min']))}.', '${expecting && !baby ? 'After the birth' : 'For your baby'}: 65 to 100% of the net income you lose, and at least ${_euro(_n(p['min']))} even if you did not work before.'),
            t('Es wird nur drei Monate rückwirkend gezahlt. Stelle den Antrag also bald nach der Geburt.', 'It is paid for only three months in arrears, so apply soon after the birth.'),
          ]
        : [
            toddler
                ? t('Basiselterngeld gibt es bis zum 14. Lebensmonat, ElterngeldPlus unter Bedingungen bis zum 32.', 'Basic parental allowance runs until the 14th month of life, ElterngeldPlus under certain conditions until the 32nd.')
                : t('Elterngeld gibt es für Eltern von Babys und Kleinkindern.', 'Parental allowance is for parents of babies and toddlers.'),
          ];
    if (x.recipient && status != Status.unlikely) {
      reasons.add(t('Auf die Grundsicherung wird es angerechnet. Wer vor der Geburt gearbeitet hat, behält bis zu ${_euro(_n(p['min']))}.', 'It is counted against basic income support. If you worked before the birth, you keep up to ${_euro(_n(p['min']))}.'));
    }
    return Benefit('elterngeld', t('Elterngeld', 'Parental allowance (Elterngeld)'), 'BEEG, §§ 1–4', 'https://familienportal.de/familienportal/familienleistungen/elterngeld',
        status, reasons, status == Status.likely ? t('${_euro(_n(p['min']))} bis ${_euro(_n(p['max']))} im Monat', '${_euro(_n(p['min']))} to ${_euro(_n(p['max']))} a month') : '');
  }

  Benefit _unemployment(BenefitInput x, {required bool allRetired}) {
    var status = Status.unlikely;
    final List<String> reasons;
    if (!x.situation.contains('unemployed')) {
      reasons = [t('Arbeitslosengeld setzt voraus, dass du arbeitslos bist oder es bald wirst.', 'You must be unemployed or about to become unemployed.')];
    } else if (allRetired) {
      reasons = [t('Ab der Regelaltersgrenze gibt es kein Arbeitslosengeld mehr.', 'There is no unemployment benefit after the standard retirement age.')];
    } else if (x.situation.contains('insured12')) {
      status = Status.likely;
      reasons = [
        t('Du warst mindestens 12 der letzten 30 Monate versichert. Es gibt ${x.minors.isNotEmpty ? '67' : '60'}\u00a0% des pauschalierten Nettolohns.', 'You were insured for at least 12 of the last 30 months. You get ${x.minors.isNotEmpty ? '67' : '60'}% of a standardised net wage.'),
        t('Melde dich spätestens am ersten Tag der Arbeitslosigkeit arbeitslos.', 'Register as unemployed on the first day of unemployment at the latest.'),
      ];
    } else {
      status = Status.maybe;
      reasons = [t('Nötig sind 12 Versicherungsmonate in den letzten 30 Monaten. Bei vielen kurzen Jobs reichen manchmal sechs.', 'You need 12 insured months within the last 30 months. With many short jobs, six are sometimes enough.')];
    }
    return Benefit('arbeitslosengeld', t('Arbeitslosengeld', 'Unemployment benefit (Arbeitslosengeld)'), 'SGB III, §§ 136–151',
        'https://www.arbeitsagentur.de/arbeitslos-arbeit-finden/arbeitslosengeld', status, reasons);
  }

  Benefit _student(BenefitInput x) {
    final student = x.situation.contains('student');
    return Benefit('bafoeg', t('BAföG', 'Student aid (BAföG)'), 'BAföG, §§ 1–11', 'https://www.xn--bafg-7qa.de', student ? Status.maybe : Status.unlikely, [
      if (!student)
        t('BAföG ist für Schule, Studium und manche Ausbildungen.', 'Student aid is for school, university and some kinds of training.')
      else if (x.age >= 45)
        t('Zu Beginn der Ausbildung darfst du höchstens 44 Jahre alt gewesen sein. Es gibt Ausnahmen.', 'You must have been 44 or younger when the training began. There are exceptions.')
      else ...[
        t('Meist zählt auch das Einkommen deiner Eltern. Das fragt dieser Check nicht ab.', 'Your parents\' income usually counts too. This check does not ask for it.'),
        t('Ein Antrag lohnt sich oft auch dann, wenn du unsicher bist.', 'Applying is often worth it even if you are unsure.'),
      ],
    ]);
  }

  Benefit _care(BenefitInput x) {
    final care = x.situation.contains('care');
    final amount = _map('careAllowance')['${x.careLevel}'];
    return Benefit(
      'pflege', t('Pflegegeld und Pflegeleistungen', 'Care allowance and care services (Pflegegeld)'), 'SGB XI, §§ 14–15, 28a, 36–45b',
      'https://www.bundesgesundheitsministerium.de/themen/pflege.html',
      x.careLevel >= 2 ? Status.likely : x.careLevel == 1 || care ? Status.maybe : Status.unlikely,
      x.careLevel >= 2
          ? [
              t('Pflegegeld gibt es, wenn Angehörige oder andere dich zu Hause pflegen.', 'You get care allowance if relatives or others look after you at home.'),
              t('Stattdessen oder kombiniert sind Sachleistungen durch einen Pflegedienst möglich.', 'Instead, or combined with it, a care service can be paid for.'),
            ]
          : [
              x.careLevel == 1
                  ? t('Bei Pflegegrad 1 gibt es kein Pflegegeld, aber Beratung, Hilfsmittel und Zuschüsse zum Umbau.', 'With care level 1 there is no care allowance, but advice, aids and grants for adapting your home.')
                  : care
                  ? t('Beantrage einen Pflegegrad bei deiner Pflegekasse. Danach richten sich alle Leistungen.', 'Apply for a care level at your care insurance fund. All benefits depend on it.')
                  : t('Voraussetzung ist ein Pflegegrad.', 'You need a recognised care level (Pflegegrad).'),
            ],
      amount == null ? '' : t('${_euro(_n(amount))} Pflegegeld im Monat', '${_euro(_n(amount))} care allowance a month'),
    );
  }
}
