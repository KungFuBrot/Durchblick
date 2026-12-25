import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'texts.dart';
import 'ui.dart';

const _topicIcons = {
  'tax': Icons.receipt_long_outlined,
  'work': Icons.work_outline,
  'pension': Icons.elderly,
  'housing': Icons.apartment,
  'climate': Icons.bolt_outlined,
  'migration': Icons.public,
  'defence': Icons.shield_outlined,
  'health': Icons.medical_services_outlined,
};

/// The parties and what their programmes say, by party or by topic. Every party has the
/// same topics and the same space; the order follows the last federal election.
class PartiesPage extends StatefulWidget {
  const PartiesPage({super.key, required this.data});

  final AppData data;

  @override
  State<PartiesPage> createState() => _PartiesPageState();
}

class _PartiesPageState extends State<PartiesPage> with AutomaticKeepAliveClientMixin {
  bool _byTopic = false;
  String _topic = 'tax';

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final t = Texts.of(context);
    final parties = widget.data.parties;
    return ListView(
      key: PageStorageKey('parties$_byTopic'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      children: [
        Choice<bool>(
          selected: _byTopic,
          options: {false: t('Nach Partei', 'By party'), true: t('Nach Thema', 'By topic')},
          onChanged: (v) => setState(() => _byTopic = v),
        ),
        const SizedBox(height: 14),
        if (_byTopic) ..._comparison(t, parties) else ..._list(t, parties),
        const SizedBox(height: 6),
        Text(
          t(
            'Kurzfassung der Programme zur Bundestagswahl am 23. Februar 2025, für alle Parteien mit denselben Themen. Forderungen, keine Beschlüsse. Einiges hat sich seitdem geändert.',
            'Summary of the programmes for the federal election on 23 February 2025, with the same topics for every party. Demands, not decisions. Some things have changed since then.',
          ),
          style: mutedText.copyWith(fontSize: 13),
        ),
      ],
    );
  }

  List<Widget> _list(Texts t, Parties parties) => [
    for (final (i, p) in parties.list.indexed) ...[
      if (i > 0 && !p.inBundestag && parties.list[i - 1].inBundestag)
        Padding(padding: const EdgeInsets.only(top: 8, bottom: 10), child: Heading(t('Nicht im Bundestag', 'Not in the Bundestag'))),
      Panel(
        onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => PartyPage(p, parties))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(t.name(p.name), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
                Text(_share(p, t), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const Icon(Icons.chevron_right, color: Palette.muted),
              ],
            ),
            const SizedBox(height: 8),
            _ShareBar(p.votes / parties.list.first.votes),
            const SizedBox(height: 8),
            Text(t(p.full, p.fullEn), style: mutedText),
          ],
        ),
      ),
    ],
  ];

  List<Widget> _comparison(Texts t, Parties parties) => [
    Wrap(
      spacing: 8,
      runSpacing: 2,
      children: [
        for (final x in parties.topics)
          ChoiceChip(
            avatar: _topic == x.key ? null : Icon(_topicIcons[x.key], size: 18),
            label: Text(t(x.de, x.en)),
            selected: _topic == x.key,
            onSelected: (_) => setState(() => _topic = x.key),
          ),
      ],
    ),
    const SizedBox(height: 12),
    for (final p in parties.list)
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t.name(p.name), style: titleText),
            const SizedBox(height: 4),
            Text(p.point(_topic, t), style: const TextStyle(fontSize: 15, height: 1.45)),
          ],
        ),
      ),
  ];
}

String _share(Party p, Texts t) => t.percent(p.votes, p.votes == 4.98 ? 2 : 1); // 4.98: just below the 5% threshold

/// One neutral colour for all parties: only the length counts.
class _ShareBar extends StatelessWidget {
  const _ShareBar(this.share);

  final double share;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: share),
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 600),
        curve: Curves.easeOutCubic,
        builder: (_, value, _) => LinearProgressIndicator(value: value, minHeight: 8, color: Palette.accent, backgroundColor: Palette.raised),
      ),
    ),
  );
}

class PartyPage extends StatelessWidget {
  const PartyPage(this.party, this.parties, {super.key});

  final Party party;
  final Parties parties;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.name(party.name))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          Text(t(party.full, party.fullEn), style: const TextStyle(fontSize: 16, height: 1.4)),
          const SizedBox(height: 4),
          Text(
            '${_share(party, t)} ${t('bei der Bundestagswahl 2025', 'in the 2025 federal election')}${party.inBundestag ? '' : t(', nicht im Bundestag', ', not in the Bundestag')}',
            style: mutedText,
          ),
          const SizedBox(height: 16),
          for (final x in parties.topics)
            Panel(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: const Color(0x268B9DFF), borderRadius: BorderRadius.circular(10)),
                    child: Icon(_topicIcons[x.key] ?? Icons.label_outline, size: 20, color: Palette.accent),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(header: true, child: Text(t(x.de, x.en), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700))),
                        const SizedBox(height: 3),
                        Text(party.point(x.key, t), style: const TextStyle(fontSize: 15, height: 1.45)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          LinkButton(t('Ganzes Programm: „${party.programme}“', 'Full programme in German: “${party.programme}”'), party.url),
        ],
      ),
    );
  }
}
