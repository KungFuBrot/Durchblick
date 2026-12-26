import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'profile.dart';
import 'rules.dart';
import 'texts.dart';
import 'ui.dart';

/// The benefits check in four small steps. What is entered lives only in this widget: it is
/// never saved, logged or sent, and it is gone when the app closes. Only the matching groups
/// ("renting", "children") are passed on to "For me", if the user agrees on the result page.
class BenefitsPage extends StatefulWidget {
  const BenefitsPage({super.key, required this.data, required this.profile});

  final AppData data;
  final Profile profile;

  @override
  State<BenefitsPage> createState() => BenefitsPageState();
}

class BenefitsPageState extends State<BenefitsPage> with AutomaticKeepAliveClientMixin {
  static const _money = ['coldRent', 'heating', 'gross', 'net', 'partnerGross', 'partnerNet', 'pension', 'otherIncome', 'assets'];
  static const _steps = 4;
  static const _levels = ['I', 'II', 'III', 'IV', 'V', 'VI', 'VII'];

  final _form = GlobalKey<FormState>();
  final _fields = {
    for (final name in ['age', 'partnerAge', ..._money]) name: TextEditingController(),
  };
  final _children = <TextEditingController>[];
  final _situation = <String>{};
  int _step = 0;
  bool _partner = false;
  bool _maintenanceMissing = false;
  int _careLevel = 0;
  Housing _housing = Housing.rent;
  int _rentLevel = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    for (final c in [..._fields.values, ..._children]) {
      c.dispose();
    }
    super.dispose();
  }

  /// One step back; false on the first one. Also used by the phone's back button.
  bool stepBack() {
    if (_step == 0) return false;
    _go(_step - 1);
    return true;
  }

  void _go(int step) {
    FocusScope.of(context).unfocus();
    setState(() => _step = step);
  }

  void _setChildren(int count) => setState(() {
    while (_children.length < count) {
      _children.add(TextEditingController());
    }
    while (_children.length > count) {
      final gone = _children.removeLast();
      WidgetsBinding.instance.addPostFrameCallback((_) => gone.dispose()); // its field is still on screen
    }
  });

  void _clear() {
    FocusScope.of(context).unfocus();
    for (final c in _fields.values) {
      c.clear();
    }
    _setChildren(0);
    setState(() {
      _situation.clear();
      _partner = _maintenanceMissing = false;
      _careLevel = _rentLevel = _step = 0;
      _housing = Housing.rent;
    });
  }

  double _value(String name) => parseAmount(_fields[name]!.text) ?? 0;

  BenefitInput _input() {
    final rent = _housing != Housing.none;
    return BenefitInput(
      age: int.parse(_fields['age']!.text),
      partnerAge: _partner ? int.parse(_fields['partnerAge']!.text) : null,
      children: [for (final c in _children) int.parse(c.text)],
      situation: {
        for (final s in _situation)
          if (s != 'insured12' || _situation.contains('unemployed')) s,
      },
      maintenanceMissing: !_partner && _children.isNotEmpty && _maintenanceMissing,
      careLevel: _situation.contains('care') ? _careLevel : 0,
      housing: _housing,
      coldRent: rent ? _value('coldRent') : 0,
      heating: rent ? _value('heating') : 0,
      rentLevel: rent ? _rentLevel : 0,
      gross: _value('gross'),
      net: _value('net'),
      partnerGross: _partner ? _value('partnerGross') : 0,
      partnerNet: _partner ? _value('partnerNet') : 0,
      pension: _value('pension'),
      otherIncome: _value('otherIncome'),
      assets: _value('assets'),
    );
  }

  void _next() {
    final wrong = _form.currentState!.validateGranularly();
    if (wrong.isNotEmpty) {
      Scrollable.ensureVisible(wrong.first.context, alignment: 0.3, duration: const Duration(milliseconds: 250));
      return;
    }
    if (_step < _steps - 1) {
      _go(_step + 1);
      return;
    }
    FocusScope.of(context).unfocus();
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ResultPage(input: _input(), rules: widget.data.rules, profile: widget.profile),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final t = Texts.of(context);
    final titles = [t('Haushalt', 'Household'), t('Situation', 'Situation'), t('Wohnen', 'Housing'), t('Geld im Monat', 'Money per month')];
    final head = Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t('Schritt ${_step + 1} von $_steps', 'Step ${_step + 1} of $_steps'), style: mutedText.copyWith(fontSize: 13)),
                    Heading(titles[_step]),
                  ],
                ),
              ),
              TextButton(onPressed: _clear, child: Text(t('Alles löschen', 'Clear all'))),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: ExcludeSemantics(
            child: Row(
              children: [
                for (var i = 0; i < _steps; i++)
                  Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      height: 5,
                      margin: EdgeInsets.only(right: i < _steps - 1 ? 5 : 0),
                      decoration: BoxDecoration(color: i <= _step ? Palette.accent : Palette.raised, borderRadius: BorderRadius.circular(3)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
    final fields = Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final child in switch (_step) {
            0 => _household(t),
            1 => _life(t),
            2 => _home(t),
            _ => _income(t),
          })
            Padding(padding: const EdgeInsets.only(bottom: 14), child: child),
        ],
      ),
    );
    final buttons = Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      child: Row(
        children: [
          if (_step > 0) ...[
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 50),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: stepBack,
              child: Text(t('Zurück', 'Back')),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: FilledButton(onPressed: _next, child: Text(_step < _steps - 1 ? t('Weiter', 'Next') : t('Ergebnis zeigen', 'Show result'))),
          ),
        ],
      ),
    );
    Widget scrolling(Widget child) =>
        SingleChildScrollView(key: ValueKey(_step), keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, child: child);
    // On low screens everything scrolls, otherwise title and buttons stay in place. This must
    // not depend on the keyboard: another layout would take the focus from the field.
    final low = MediaQuery.sizeOf(context).height < 320 + MediaQuery.textScalerOf(context).scale(200);
    return Form(
      key: _form,
      child: low
          ? scrolling(Column(children: [head, fields, buttons]))
          : Column(
              children: [
                head,
                Expanded(child: scrolling(fields)),
                buttons,
              ],
            ),
    );
  }

  List<Widget> _household(Texts t) => [
    Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.verified_user_outlined, color: Palette.good, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            t(
              'Eine erste Einschätzung zu zwölf Leistungen. Deine Angaben bleiben auf diesem Gerät und werden nicht gespeichert.',
              'A first estimate for twelve benefits. What you enter stays on this device and is not saved.',
            ),
            style: mutedText,
          ),
        ),
      ],
    ),
    _AgeField(t('Dein Alter', 'Your age'), _fields['age']!, 15, 110),
    Choice<bool>(
      selected: _partner,
      options: {false: t('Ohne Partner/in', 'No partner'), true: t('Mit Partner/in', 'With partner')},
      onChanged: (on) => setState(() => _partner = on),
    ),
    if (_partner) _AgeField(t('Alter Partner/in', "Partner's age"), _fields['partnerAge']!, 15, 110),
    _Stepper(
      label: t('Kinder unter 25 im Haushalt', 'Children under 25 in the household'),
      less: t('Ein Kind weniger', 'One child less'),
      more: t('Ein Kind mehr', 'One more child'),
      value: _children.length,
      max: 8,
      onChanged: _setChildren,
    ),
    if (_children.isNotEmpty) ...[
      Text(t('Alter der Kinder, für Babys unter einem Jahr 0', 'Age of the children, 0 for babies under one year'), style: mutedText),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [for (final (i, c) in _children.indexed) SizedBox(width: 100, child: _AgeField(t('Kind ${i + 1}', 'Child ${i + 1}'), c, 0, 24))],
      ),
      if (!_partner)
        _Check(
          t('Der andere Elternteil zahlt keinen, zu wenig oder unregelmäßig Unterhalt', 'The other parent pays no maintenance, too little, or irregularly'),
          _maintenanceMissing,
          (on) => setState(() => _maintenanceMissing = on),
        ),
    ],
  ];

  List<Widget> _life(Texts t) {
    final options = {
      'unemployed': t('Arbeitslos oder bald arbeitslos', 'Unemployed or about to be'),
      'insured12': t('In den letzten 30 Monaten mindestens 12 Monate angestellt', 'Employed for at least 12 of the last 30 months'),
      'recipient': t('Ich bekomme schon Grundsicherung (früher Bürgergeld)', 'I already get basic income support (Grundsicherung, formerly Bürgergeld)'),
      'student': t('In Schule, Studium oder Ausbildung', 'At school, studying or in training'),
      'pregnant': t('Schwanger (ab der 13. Woche)', 'Pregnant (from week 13)'),
      'disabled': t('Dauerhaft voll erwerbsgemindert', 'Permanent full reduction in earning capacity'),
      'care': t('Pflege oder Hilfe im Alltag nötig', 'In need of care or help in daily life'),
    };
    return [
      Text(
        _partner
            ? t('Was trifft auf mindestens einen von euch zu?', 'What applies to at least one of you?')
            : t('Was trifft auf dich zu? Wenn nichts passt, geh einfach weiter.', 'What applies to you? If nothing does, just go on.'),
        style: mutedText,
      ),
      Column(
        children: [
          for (final MapEntry(key: id, value: text) in options.entries)
            if (id != 'insured12' || _situation.contains('unemployed'))
              _Check(text, _situation.contains(id), (on) => setState(() => on ? _situation.add(id) : _situation.remove(id))),
        ],
      ),
      if (_situation.contains('care')) ...[
        Text(t('Pflegegrad', 'Care level (Pflegegrad)'), style: mutedText),
        Wrap(
          spacing: 8,
          children: [
            for (var i = 0; i <= 5; i++)
              ChoiceChip(
                label: Text(i == 0 ? t('noch keiner', 'none yet') : '$i'),
                selected: _careLevel == i,
                onSelected: (_) => setState(() => _careLevel = i),
              ),
          ],
        ),
      ],
    ];
  }

  List<Widget> _home(Texts t) => [
    Choice<Housing>(
      selected: _housing,
      options: {Housing.rent: t('Miete', 'Rent'), Housing.own: t('Eigentum', 'Own home'), Housing.none: t('Keine Kosten', 'No costs')},
      onChanged: (h) => setState(() => _housing = h),
    ),
    if (_housing == Housing.none)
      Text(t('Du wohnst zum Beispiel kostenlos bei Angehörigen.', 'For example, you live with relatives for free.'), style: mutedText)
    else ...[
      _MoneyField(
        _housing == Housing.own ? t('Belastung mit Nebenkosten', 'Costs including charges') : t('Miete mit Nebenkosten', 'Rent including charges'),
        _fields['coldRent']!,
        help: _housing == Housing.own
            ? t('Kreditrate, Grundsteuer, Instandhaltung im Monat', 'Loan payment, property tax, maintenance per month')
            : t('im Monat, ohne Heizung und Strom', 'per month, without heating and electricity'),
        check: (v) => v > 0 ? null : t('Bitte einen Betrag angeben oder „Keine Kosten“ wählen', 'Please enter an amount or choose “No costs”'),
      ),
      _MoneyField(t('Heizung', 'Heating'), _fields['heating']!, help: t('im Monat, mit Warmwasser', 'per month, including hot water')),
      Text(t('Mietenstufe deiner Stadt, falls du sie kennst', 'Rent level (Mietenstufe) of your town, if you know it'), style: mutedText),
      Wrap(
        spacing: 8,
        children: [
          for (final (i, name) in _levels.indexed)
            ChoiceChip(label: Text(name), selected: _rentLevel == i + 1, onSelected: (on) => setState(() => _rentLevel = on ? i + 1 : 0)),
        ],
      ),
    ],
  ];

  List<Widget> _income(Texts t) => [
    Text(t('Was es nicht gibt, lässt du leer.', 'Leave empty what does not apply.'), style: mutedText),
    _MoneyField(t('Dein Lohn brutto', 'Your gross pay'), _fields['gross']!),
    _MoneyField(t('Dein Lohn netto', 'Your net pay'), _fields['net']!, check: (v) => _netProblem(t, v, 'net', 'gross')),
    if (_partner) ...[
      _MoneyField(t('Partner/in brutto', "Partner's gross pay"), _fields['partnerGross']!),
      _MoneyField(t('Partner/in netto', "Partner's net pay"), _fields['partnerNet']!, check: (v) => _netProblem(t, v, 'partnerNet', 'partnerGross')),
    ],
    _MoneyField(t('Renten', 'Pensions'), _fields['pension']!, help: t('zusammen, Zahlbetrag', 'together, as paid out')),
    _MoneyField(
      t('Anderes Einkommen', 'Other income'),
      _fields['otherIncome']!,
      help: t('z. B. Arbeitslosengeld, Unterhalt. Ohne Kindergeld und Wohngeld', 'e.g. unemployment benefit, maintenance. Without child and housing benefit'),
    ),
    _MoneyField(
      t('Erspartes insgesamt', 'Total savings'),
      _fields['assets']!,
      help: t('ohne Auto, eigene Wohnung und Altersvorsorge', 'without car, own home and retirement savings'),
    ),
  ];

  String? _netProblem(Texts t, double net, String netField, String grossField) {
    final gross = _value(grossField);
    if (net > gross) return t('Netto kann nicht höher sein als brutto', 'Net cannot be higher than gross');
    if (gross > widget.data.rules.minijob && _fields[netField]!.text.trim().isEmpty) {
      return t('Bitte auch den Nettolohn angeben', 'Please enter the net pay too');
    }
    return null;
  }
}

/// "1.250,50", "1,250.50" or "1250.5" -> 1250.5; null if it is not an amount.
double? parseAmount(String text) {
  var s = text.trim().replaceAll(RegExp(r'[\s€]'), '');
  final comma = s.lastIndexOf(','), dot = s.lastIndexOf('.');
  if (comma >= 0 && dot >= 0) {
    // The later one is the decimal sign, the other one groups thousands.
    s = comma > dot ? s.replaceAll('.', '').replaceAll(',', '.') : s.replaceAll(',', '');
  } else if (RegExp(r'^\d{1,3}([.,]\d{3})+$').hasMatch(s)) {
    s = s.replaceAll(RegExp('[.,]'), '');
  } else {
    s = s.replaceAll(',', '.');
  }
  if (!RegExp(r'^\d+(\.\d*)?$').hasMatch(s)) return null;
  final value = double.tryParse(s);
  return value != null && value < 1e9 ? value : null;
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.label, required this.less, required this.more, required this.value, required this.max, required this.onChanged});

  final String label, less, more;
  final int value, max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(label, style: const TextStyle(fontSize: 15.5))),
      IconButton.outlined(tooltip: less, onPressed: value > 0 ? () => onChanged(value - 1) : null, icon: const Icon(Icons.remove)),
      SizedBox(
        width: 40,
        child: Text(
          '$value',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
        ),
      ),
      IconButton.outlined(tooltip: more, onPressed: value < max ? () => onChanged(value + 1) : null, icon: const Icon(Icons.add)),
    ],
  );
}

class _Check extends StatelessWidget {
  const _Check(this.text, this.value, this.onChanged);

  final String text;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => CheckboxListTile(
    contentPadding: EdgeInsets.zero,
    controlAffinity: ListTileControlAffinity.leading,
    title: Text(text, style: const TextStyle(fontSize: 15.5)),
    value: value,
    onChanged: (on) => onChanged(on!),
  );
}

/// Number keyboard without suggestions and without the keyboard learning from it.
class _NumberField extends StatelessWidget {
  const _NumberField({required this.label, required this.controller, required this.validator, this.help, this.suffix, this.decimal = false});

  final String label;
  final TextEditingController controller;
  final String? Function(String) validator;
  final String? help, suffix;
  final bool decimal;

  @override
  Widget build(BuildContext context) => TextFormField(
    key: ObjectKey(controller),
    controller: controller,
    keyboardType: TextInputType.numberWithOptions(decimal: decimal),
    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(decimal ? '[0-9.,]' : '[0-9]')), LengthLimitingTextInputFormatter(decimal ? 12 : 3)],
    autocorrect: false,
    enableSuggestions: false,
    enableIMEPersonalizedLearning: false,
    textInputAction: TextInputAction.next,
    decoration: InputDecoration(labelText: label, helperText: help, suffixText: suffix),
    validator: (text) => validator(text ?? ''),
  );
}

class _AgeField extends StatelessWidget {
  const _AgeField(this.label, this.controller, this.min, this.max);

  final String label;
  final TextEditingController controller;
  final int min, max;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    return _NumberField(
      label: label,
      controller: controller,
      validator: (text) {
        final age = int.tryParse(text);
        return age != null && age >= min && age <= max ? null : t('$min bis $max', '$min to $max');
      },
    );
  }
}

class _MoneyField extends StatelessWidget {
  const _MoneyField(this.label, this.controller, {this.help, this.check});

  final String label;
  final TextEditingController controller;
  final String? help;
  final String? Function(double)? check;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    return _NumberField(
      label: label,
      controller: controller,
      help: help,
      suffix: '€',
      decimal: true,
      validator: (text) {
        final value = text.trim().isEmpty ? 0.0 : parseAmount(text);
        return value == null ? t('Bitte einen Betrag wie 1250 eingeben', 'Please enter an amount like 1250') : check?.call(value);
      },
    );
  }
}

// ---------------------------------------------------------------- result

class ResultPage extends StatelessWidget {
  const ResultPage({super.key, required this.input, required this.rules, required this.profile});

  final BenefitInput input;
  final BenefitRules rules;
  final Profile profile;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    final results = rules.check(input, t);
    final mine = traitsOf(input);
    final unlikely = [
      for (final r in results)
        if (r.status == Status.unlikely) r,
    ];
    return Scaffold(
      appBar: AppBar(title: Text(t('Deine Einschätzung', 'Your estimate'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          Text(t('Tippe auf eine Leistung für Gründe und Antrag.', 'Tap a benefit for reasons and how to apply.'), style: mutedText),
          for (final (status, title, icon, color) in [
            (Status.likely, t('Wahrscheinlich ja', 'Probably yes'), Icons.check_circle, Palette.good),
            (Status.maybe, t('Lohnt sich zu prüfen', 'Worth checking'), Icons.help, Palette.warn),
            (Status.have, t('Bekommst du schon', 'You already get this'), Icons.task_alt, Palette.accent),
          ])
            if (results.any((r) => r.status == status)) ...[
              Padding(padding: const EdgeInsets.only(top: 18, bottom: 10), child: Heading(title)),
              for (final r in results)
                if (r.status == status) _BenefitCard(r, icon, color),
            ],
          const SizedBox(height: 8),
          if (mine.isNotEmpty)
            ListenableBuilder(
              listenable: profile,
              builder: (context, _) => Panel(
                border: const Color(0x668B9DFF),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t('Abstimmungen, die dich betreffen', 'Votes that concern you'), style: titleText),
                    const SizedBox(height: 6),
                    Text(
                      '${t('Aus deinen Angaben passt', 'From what you entered')}: ${[for (final x in traits)
                        if (mine.contains(x.key)) t(x.de, x.en)].join(', ')}.',
                      style: const TextStyle(height: 1.45),
                    ),
                    const SizedBox(height: 10),
                    if (profile.chosen.containsAll(mine))
                      Text(t('Übernommen. Du findest sie unter Politik, „Für mich“.', 'Done. You find them under Politics, “For me”.'), style: mutedText)
                    else
                      FilledButton.tonal(onPressed: () => profile.addAll(mine), child: Text(t('Für „Für mich“ übernehmen', 'Use for “For me”'))),
                  ],
                ),
              ),
            ),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              key: const PageStorageKey('unlikely'),
              tilePadding: const EdgeInsets.symmetric(horizontal: 4),
              title: Text(t('Eher nicht (${unlikely.length})', 'Rather not (${unlikely.length})'), style: titleText.copyWith(color: Palette.muted)),
              children: [for (final r in unlikely) _BenefitCard(r, Icons.remove_circle, Palette.muted)],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            t(
              'Rechtsstand ${rules.validFor}, geprüft am ${t.longDate(rules.asOf)}. Beträge sind grobe Schätzungen. Das ist eine Orientierung und keine Rechtsberatung. Entscheidend ist der Bescheid der zuständigen Stelle. Viele Leistungen gibt es erst ab dem Monat, in dem du den Antrag stellst. Ohne deutsche Staatsangehörigkeit können weitere Voraussetzungen gelten. Kostenlos beraten Sozialverbände, Caritas, Diakonie, AWO und die Verbraucherzentralen.',
              'Rules checked on ${t.longDate(rules.asOf)}. Amounts are rough estimates. This is orientation, not legal advice. The official notice of the responsible office decides. Many benefits are only paid from the month in which you apply. Without German citizenship, further conditions may apply. Welfare associations, Caritas, Diakonie, AWO and consumer advice centres give free advice.',
            ),
            style: mutedText.copyWith(fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _BenefitCard extends StatelessWidget {
  const _BenefitCard(this.benefit, this.icon, this.color);

  final Benefit benefit;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Panel(
    padding: EdgeInsets.zero,
    child: Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        key: PageStorageKey(benefit.id),
        leading: Icon(icon, color: color),
        title: Text(benefit.name, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, height: 1.3)),
        subtitle: benefit.amount.isEmpty
            ? null
            : Text(
                benefit.amount,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Palette.accent, height: 1.4),
              ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final reason in benefit.reasons)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(reason, style: const TextStyle(height: 1.45)),
            ),
          if (benefit.law.isNotEmpty) Text(benefit.law, style: mutedText.copyWith(fontSize: 13)),
          if (benefit.link.isNotEmpty)
            LinkButton(Texts.of(context)('Informationen und Antrag', 'Information and application (German)'), benefit.link),
        ],
      ),
    ),
  );
}
