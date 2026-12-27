/// One vote: as a card in the lists, and as a page of its own.
library;

import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'parliament.dart';
import 'profile.dart';
import 'texts.dart';
import 'ui.dart';

/// A round sign for a position: tick, cross, line, or a split circle.
class VoteMark extends StatelessWidget {
  const VoteMark(this.position, {super.key, this.size = 28});

  final Position position;
  final double size;

  @override
  Widget build(BuildContext context) {
    final side = position.side;
    return Container(
      width: size,
      height: size,
      decoration: position.split
          ? const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: [Palette.pro, Palette.pro, Palette.contra, Palette.contra], stops: [0, 0.5, 0.5, 1]),
            )
          : BoxDecoration(shape: BoxShape.circle, color: side == null ? Palette.absent : sideColors[side]),
      child: position.split || side == null
          ? null
          : Icon(
              switch (side) {
                Side.pro => Icons.check_rounded,
                Side.contra => Icons.close_rounded,
                _ => Icons.remove_rounded,
              },
              size: size * 0.7,
              color: Colors.white,
            ),
    );
  }
}

class PollCard extends StatelessWidget {
  const PollCard(this.poll, {super.key, this.groups});

  final Poll poll;

  /// The user's groups, to say why the vote is in the list.
  final Set<String>? groups;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    final effect = poll.effectIn(t);
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => PollPage(poll))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(poll.titleIn(t), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.35)),
          const SizedBox(height: 5),
          _Result(poll),
          if (groups != null) ...[
            const SizedBox(height: 10),
            _Reasons(poll, groups!),
            if (effect != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(effect, style: const TextStyle(fontSize: 14.5, height: 1.45))),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              for (final party in poll.parties)
                if (party.key != 'fraktionslos')
                  Expanded(
                    child: Semantics(
                      label: '${t.name(party.name)}: ${poll.positionOf(party).text(t)}',
                      excludeSemantics: true,
                      child: Column(
                        children: [
                          VoteMark(poll.positionOf(party)),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(party.key == 'linke' ? t('Linke', 'Left') : t.name(party.name), style: mutedText.copyWith(fontSize: 12)),
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The groups that connect a vote with the user.
class _Reasons extends StatelessWidget {
  const _Reasons(this.poll, this.groups);

  final Poll poll;
  final Set<String> groups;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final x in traits)
          if (poll.affects.contains(x.key) && groups.contains(x.key)) _Tag(x.icon, t(x.de, x.en)),
        if (poll.affects.contains('all')) _Tag(Icons.groups_outlined, t('Betrifft fast alle', 'Concerns almost everyone')),
      ],
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(color: Palette.tint, borderRadius: BorderRadius.circular(8)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: Palette.accent),
        const SizedBox(width: 5),
        Flexible(child: Text(text, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600))),
      ],
    ),
  );
}

class _Result extends StatelessWidget {
  const _Result(this.poll);

  final Poll poll;

  @override
  Widget build(BuildContext context) {
    final sides = poll.total.sides(inverted: poll.inverted);
    return Text.rich(
      TextSpan(
        text: poll.resultText(Texts.of(context)),
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        children: [
          TextSpan(text: '  ·  ${sides[Side.pro]} : ${sides[Side.contra]}', style: const TextStyle(color: Palette.muted, fontWeight: FontWeight.w400)),
        ],
      ),
    );
  }
}

class PollPage extends StatelessWidget {
  const PollPage(this.poll, {super.key});

  final Poll poll;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    final effect = poll.effectIn(t);
    final explanation = poll.explanation(t);
    return Scaffold(
      appBar: AppBar(title: Text(t('Abstimmung', 'Vote'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          Text(poll.titleIn(t), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, height: 1.28, letterSpacing: -0.2)),
          const SizedBox(height: 8),
          Text('${t.longDate(poll.date)} · ${poll.topics.map(t.name).join(', ')}', style: mutedText),
          const SizedBox(height: 14),
          Panel(
            child: Column(
              children: [
                Text(poll.resultText(t), style: titleText),
                const SizedBox(height: 12),
                ParliamentChart(poll),
                const SizedBox(height: 14),
                const _SideLegend(),
                const SizedBox(height: 10),
                Explain(t('Jeder Punkt ist ein Sitz im Bundestag, die Farbe zeigt die Stimme. Die Fraktionen sitzen nebeneinander, die Balken darunter zeigen sie einzeln.', 'Every dot is a seat in the Bundestag, the colour shows the vote. The groups sit side by side; the bars below show them one by one.')),
              ],
            ),
          ),
          if (effect != null)
            Panel(
              border: const Color(0x668B9DFF),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t('Was bedeutet das im Alltag?', 'What does this mean in daily life?'), style: titleText),
                  const SizedBox(height: 6),
                  Text(effect, style: const TextStyle(fontSize: 15.5, height: 1.5)),
                  const SizedBox(height: 8),
                  Text(t('Eigene Einordnung ohne Wertung, keine Rechtsberatung.', 'Our own note without judgement, not legal advice.'), style: mutedText.copyWith(fontSize: 13)),
                ],
              ),
            ),
          const SizedBox(height: 6),
          Heading(t('Fraktionen', 'Parliamentary groups')),
          const SizedBox(height: 10),
          for (final party in poll.parties)
            if (party.key != 'fraktionslos') _PartyRow(poll, party),
          const SizedBox(height: 10),
          Heading(t('Worum ging es?', 'What was it about?')),
          const SizedBox(height: 8),
          SelectableText(poll.summary, style: const TextStyle(fontSize: 15.5, height: 1.5)),
          if (explanation.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text(explanation, style: mutedText)),
          if (poll.sourceTitle != null)
            Padding(padding: const EdgeInsets.only(top: 8), child: Text('${t('Titel in der Quelle', 'Title in the source')}: ${poll.sourceTitle}', style: mutedText)),
          const SizedBox(height: 8),
          if (!t.german)
            LinkButton(
              'Translate this text (Google)',
              Uri.https('translate.google.com', '/', {'sl': 'de', 'tl': 'en', 'op': 'translate', 'text': poll.summary}).toString(),
            ),
          LinkButton(t('Einzelne Abgeordnete ansehen', 'See individual members'), poll.url),
          Text(t('Quelle: abgeordnetenwatch.de', 'Source: abgeordnetenwatch.de, in German'), style: mutedText.copyWith(fontSize: 13)),
        ],
      ),
    );
  }
}

class _SideLegend extends StatelessWidget {
  const _SideLegend();

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 14,
    runSpacing: 4,
    children: [
      for (final side in Side.values)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: sideColors[side], shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Flexible(child: Text(sideName(side, Texts.of(context)), style: mutedText.copyWith(fontSize: 13))),
          ],
        ),
    ],
  );
}

class _PartyRow extends StatelessWidget {
  const _PartyRow(this.poll, this.party);

  final Poll poll;
  final PartyVotes party;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    final sides = party.votes.sides(inverted: poll.inverted);
    final shown = [for (final s in Side.values) if (sides[s]! > 0) s];
    final numbers = [for (final s in shown) '${sides[s]} ${sideName(s, t)}'].join(' · ');
    return Semantics(
      label: '${t.name(party.name)}: $numbers',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(t.name(party.name), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
                const SizedBox(width: 12),
                Expanded(child: Text(poll.positionOf(party).text(t), textAlign: TextAlign.end, style: mutedText)),
              ],
            ),
            const SizedBox(height: 5),
            SizedBox(
              height: 14,
              child: Row(
                children: [
                  for (final s in shown)
                    Expanded(
                      flex: sides[s]!,
                      child: Container(
                        margin: EdgeInsets.only(right: s == shown.last ? 0 : 2),
                        decoration: BoxDecoration(color: sideColors[s], borderRadius: BorderRadius.circular(4)),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(numbers, style: mutedText.copyWith(fontSize: 13)),
          ],
        ),
      ),
    );
  }
}
