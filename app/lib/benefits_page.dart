import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'format.dart';
import 'rules.dart';
import 'ui.dart';

/// The benefits check. What is entered lives only in this widget: it is never saved,
/// logged or sent, and it is gone when the app closes.
class BenefitsPage extends StatefulWidget {
  const BenefitsPage({super.key, required this.data});

  final AppData data;

  @override
  State<BenefitsPage> createState() => _BenefitsPageState();
}

class _BenefitsPageState extends State<BenefitsPage> with AutomaticKeepAliveClientMixin {
  static const _money = ['coldRent', 'heating', 'gross', 'net', 'partnerGross', 'partnerNet', 'pension', 'otherIncome', 'assets'];
  static const _situations = {
    'unemployed': 'Arbeitslos oder bald arbeitslos',
    'insured12': 'In den letzten 30 Monaten mindestens 12 Monate angestellt',
    'student': 'In Schule, Studium oder Ausbildung',
    'pregnant': 'Schwanger (ab der 13. Woche)',
    'disabled': 'Dauerhaft voll erwerbsgemindert',
    'care': 'Pflege oder Hilfe im Alltag nötig',
  };

  final _form = GlobalKey<FormState>();
  final _fields = {for (final name in ['age', 'partnerAge', ..._money]) name: TextEditingController()};
  final _children = <TextEditingController>[];
  final _situation = <String>{};
  bool _partner = false;
  bool _maintenanceMissing = false;
  int _careLevel = 0;
  Housing _housing = Housing.rent;
  int _rentLevel = 0;
  int _reset = 0; // rebuilds the dropdowns after clearing

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    for (final c in [..._fields.values, ..._children]) {
      c.dispose();
    }
    super.dispose();
  }

  void _setChildren(int count) => setState(() {
    while (_children.length > count) {
      _children.removeLast().dispose();
    }
    while (_children.length < count) {
      _children.add(TextEditingController());
    }
  });

  void _clear() {
    FocusScope.of(context).unfocus();
    // First, while the fields of the children still have their controllers.
    _form.currentState?.reset();
    setState(() {
      for (final c in _fields.values) {
        c.clear();
      }
      _situation.clear();
      _partner = _maintenanceMissing = false;
      _careLevel = _rentLevel = 0;
      _housing = Housing.rent;
      _reset++;
    });
    _setChildren(0);
  }

  double _value(String name) => parseAmount(_fields[name]!.text) ?? 0;

  BenefitInput _input() {
    final unemployed = _situation.contains('unemployed');
    final care = _situation.contains('care');
    final rent = _housing != Housing.none;
    return BenefitInput(
      age: int.parse(_fields['age']!.text),
      partnerAge: _partner ? int.parse(_fields['partnerAge']!.text) : null,
      children: [for (final c in _children) int.parse(c.text)],
      situation: {for (final s in _situation) if (s != 'insured12' || unemployed) s},
      maintenanceMissing: !_partner && _children.isNotEmpty && _maintenanceMissing,
      careLevel: care ? _careLevel : 0,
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

  void _check() {
    FocusScope.of(context).unfocus();
    final wrong = _form.currentState!.validateGranularly();
    if (wrong.isNotEmpty) {
      Scrollable.ensureVisible(wrong.first.context, alignment: 0.3, duration: const Duration(milliseconds: 250));
      return;
    }
    final results = widget.data.rules.check(_input());
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ResultPage(results: results, rules: widget.data.rules)));
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final rent = _housing != Housing.none;
    return Form(
      key: _form,
      child: SingleChildScrollView(
        key: const PageStorageKey('benefits'),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Ein paar Angaben genügen für eine erste Einschätzung zu zwölf Leistungen.', style: TextStyle(fontSize: 15.5, height: 1.45)),
            const SizedBox(height: 12),
            const Panel(
              border: Color(0x800AAC23),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.verified_user_outlined, color: Palette.good),
                  SizedBox(width: 12),
                  Expanded(child: Text('Deine Angaben bleiben auf diesem Gerät. Sie werden nicht gespeichert und nicht gesendet. Beim Schließen der App sind sie weg.', style: TextStyle(height: 1.4))),
                ],
              ),
            ),
            _Group('Haushalt', [
              _AgeField('Dein Alter', _fields['age']!, 15, 110),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Ich lebe mit Partner oder Partnerin'),
                value: _partner,
                onChanged: (on) => setState(() => _partner = on),
              ),
              if (_partner) _AgeField('Alter Partner/in', _fields['partnerAge']!, 15, 110),
              DropdownButtonFormField<int>(
                key: ValueKey('children$_reset'),
                isExpanded: true,
                initialValue: _children.length,
                decoration: const InputDecoration(labelText: 'Kinder unter 25 im Haushalt'),
                items: [for (var i = 0; i <= 6; i++) DropdownMenuItem(value: i, child: Text('$i'))],
                onChanged: (n) => _setChildren(n!),
              ),
              if (_children.isNotEmpty) ...[
                const Text('Alter der Kinder, für Babys unter einem Jahr 0', style: mutedText),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final (i, c) in _children.indexed) SizedBox(width: 100, child: _AgeField('Kind ${i + 1}', c, 0, 24)),
                  ],
                ),
                if (!_partner)
                  _Check('Der andere Elternteil zahlt keinen, zu wenig oder unregelmäßig Unterhalt', _maintenanceMissing, (on) => setState(() => _maintenanceMissing = on)),
              ],
            ]),
            _Group('Situation', [
              Text(_partner ? 'Was trifft auf mindestens einen von euch zu?' : 'Was trifft auf dich zu?', style: mutedText),
              Column(
                children: [
                  for (final MapEntry(key: id, value: text) in _situations.entries)
                    if (id != 'insured12' || _situation.contains('unemployed'))
                      _Check(text, _situation.contains(id), (on) => setState(() => on ? _situation.add(id) : _situation.remove(id))),
                ],
              ),
              if (_situation.contains('care'))
                DropdownButtonFormField<int>(
                  key: ValueKey('care$_reset'),
                  isExpanded: true,
                  initialValue: _careLevel,
                  decoration: const InputDecoration(labelText: 'Pflegegrad'),
                  items: [for (var i = 0; i <= 5; i++) DropdownMenuItem(value: i, child: Text(i == 0 ? 'noch keiner' : '$i'))],
                  onChanged: (n) => setState(() => _careLevel = n!),
                ),
            ]),
            _Group('Wohnen', [
              DropdownButtonFormField<Housing>(
                key: ValueKey('housing$_reset'),
                isExpanded: true,
                initialValue: _housing,
                decoration: const InputDecoration(labelText: 'Du wohnst'),
                items: const [
                  DropdownMenuItem(value: Housing.rent, child: Text('zur Miete')),
                  DropdownMenuItem(value: Housing.own, child: Text('im Eigentum')),
                  DropdownMenuItem(value: Housing.none, child: Text('ohne eigene Wohnkosten')),
                ],
                onChanged: (h) => setState(() => _housing = h!),
              ),
              if (rent) ...[
                _MoneyField(
                  _housing == Housing.own ? 'Belastung mit Nebenkosten' : 'Miete mit Nebenkosten',
                  _fields['coldRent']!,
                  help: _housing == Housing.own ? 'Kreditrate, Grundsteuer, Instandhaltung im Monat' : 'im Monat, ohne Heizung und Strom',
                  check: (v) => v > 0 ? null : 'Bitte Wohnkosten angeben oder „ohne eigene Wohnkosten“ wählen',
                ),
                _MoneyField('Heizung', _fields['heating']!, help: 'im Monat, mit Warmwasser'),
                DropdownButtonFormField<int>(
                  key: ValueKey('level$_reset'),
                  isExpanded: true,
                  initialValue: _rentLevel,
                  decoration: const InputDecoration(labelText: 'Mietenstufe', helperText: 'Steht auf der Seite deiner Stadt'),
                  items: [for (final (i, name) in const ['weiß ich nicht', 'I', 'II', 'III', 'IV', 'V', 'VI', 'VII'].indexed) DropdownMenuItem(value: i, child: Text(name))],
                  onChanged: (n) => setState(() => _rentLevel = n!),
                ),
              ],
            ]),
            _Group('Geld im Monat', [
              _MoneyField('Dein Lohn brutto', _fields['gross']!),
              _MoneyField('Dein Lohn netto', _fields['net']!, check: (v) => _netProblem(v, 'net', 'gross')),
              if (_partner) ...[
                _MoneyField('Partner/in brutto', _fields['partnerGross']!),
                _MoneyField('Partner/in netto', _fields['partnerNet']!, check: (v) => _netProblem(v, 'partnerNet', 'partnerGross')),
              ],
              _MoneyField('Renten', _fields['pension']!, help: 'zusammen, Zahlbetrag'),
              _MoneyField('Anderes Einkommen', _fields['otherIncome']!, help: 'z. B. Arbeitslosengeld, Unterhalt. Ohne Kindergeld und Wohngeld'),
              _MoneyField('Erspartes insgesamt', _fields['assets']!, help: 'ohne Auto, eigene Wohnung und Altersvorsorge'),
            ]),
            FilledButton(onPressed: _check, child: const Text('Leistungen prüfen')),
            const SizedBox(height: 8),
            TextButton(onPressed: _clear, child: const Text('Alles löschen')),
          ],
        ),
      ),
    );
  }

  String? _netProblem(double net, String netField, String grossField) {
    final gross = _value(grossField);
    if (net > gross) return 'Netto kann nicht höher sein als brutto';
    if (gross > widget.data.rules.minijob && _fields[netField]!.text.trim().isEmpty) return 'Bitte auch den Nettolohn angeben';
    return null;
  }
}

/// "1.250,50" or "1250.5" -> 1250.5; null if it is not an amount.
double? parseAmount(String text) {
  var t = text.trim().replaceAll(RegExp(r'[\s€]'), '');
  if (t.contains(',')) {
    t = t.replaceAll('.', '').replaceAll(',', '.');
  } else if (RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(t)) {
    t = t.replaceAll('.', '');
  }
  if (!RegExp(r'^\d+(\.\d*)?$').hasMatch(t)) return null;
  final value = double.tryParse(t);
  return value != null && value < 1e9 ? value : null;
}

class _Group extends StatelessWidget {
  const _Group(this.title, this.children);

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, child: Text(title, style: titleText)),
        for (final child in children) Padding(padding: const EdgeInsets.only(top: 14), child: child),
      ],
    ),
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
    visualDensity: VisualDensity.compact,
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
  Widget build(BuildContext context) => _NumberField(
    label: label,
    controller: controller,
    validator: (text) {
      final age = int.tryParse(text);
      return age != null && age >= min && age <= max ? null : '$min bis $max';
    },
  );
}

class _MoneyField extends StatelessWidget {
  const _MoneyField(this.label, this.controller, {this.help, this.check});

  final String label;
  final TextEditingController controller;
  final String? help;
  final String? Function(double)? check;

  @override
  Widget build(BuildContext context) => _NumberField(
    label: label,
    controller: controller,
    help: help,
    suffix: '€',
    decimal: true,
    validator: (text) {
      final value = text.trim().isEmpty ? 0.0 : parseAmount(text);
      return value == null ? 'Bitte einen Betrag wie 1250 oder 1.250,50 eingeben' : check?.call(value);
    },
  );
}

// ---------------------------------------------------------------- result

class ResultPage extends StatelessWidget {
  const ResultPage({super.key, required this.results, required this.rules});

  final List<Benefit> results;
  final BenefitRules rules;

  @override
  Widget build(BuildContext context) {
    Iterable<Benefit> of(Status s) => results.where((r) => r.status == s);
    final unlikely = of(Status.unlikely).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Deine Einschätzung')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          Text('Rechtsstand ${rules.validFor}, geprüft am ${longDate(rules.asOf)}. Beträge sind grobe Schätzungen.', style: mutedText),
          for (final (status, title, icon, color) in const [
            (Status.likely, 'Wahrscheinlich ja', Icons.check_circle_outline, Palette.good),
            (Status.maybe, 'Lohnt sich zu prüfen', Icons.help_outline, Palette.warn),
          ])
            if (of(status).isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(top: 20, bottom: 10),
                child: Row(children: [Icon(icon, color: color), const SizedBox(width: 9), Text(title, style: titleText)]),
              ),
              for (final r in of(status)) _BenefitCard(r),
            ],
          if (unlikely.isNotEmpty)
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(horizontal: 4),
                title: Text('Eher nicht (${unlikely.length})', style: titleText.copyWith(color: Palette.muted)),
                children: [for (final r in unlikely) _BenefitCard(r)],
              ),
            ),
          const SizedBox(height: 10),
          const Panel(
            child: Text(
              'Das ist eine Orientierung und keine Rechtsberatung. Entscheidend ist der Bescheid der zuständigen Stelle. Viele Leistungen gibt es erst ab dem Monat, '
              'in dem du den Antrag stellst. Ohne deutsche Staatsangehörigkeit können weitere Voraussetzungen gelten. Kostenlos beraten Sozialverbände, Caritas, '
              'Diakonie, AWO und die Verbraucherzentralen.',
              style: mutedText,
            ),
          ),
        ],
      ),
    );
  }
}

class _BenefitCard extends StatelessWidget {
  const _BenefitCard(this.benefit);

  final Benefit benefit;

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(benefit.name, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, height: 1.3)),
        if (benefit.amount.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 3), child: Text(benefit.amount, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Palette.accent))),
        for (final reason in benefit.reasons) Padding(padding: const EdgeInsets.only(top: 6), child: Text(reason, style: const TextStyle(height: 1.4))),
        const SizedBox(height: 6),
        Text(benefit.law, style: mutedText.copyWith(fontSize: 13)),
        LinkButton('Informationen und Antrag', benefit.link),
      ],
    ),
  );
}
