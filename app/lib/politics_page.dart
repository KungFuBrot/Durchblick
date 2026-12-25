import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'format.dart';
import 'ui.dart';

const _sideNames = {Side.pro: 'dafür', Side.contra: 'dagegen', Side.abstain: 'enthalten', Side.absent: 'nicht abgestimmt'};
const _sideColors = {Side.pro: Palette.pro, Side.contra: Palette.contra, Side.abstain: Palette.abstain, Side.absent: Palette.absent};

class PoliticsPage extends StatefulWidget {
  const PoliticsPage({super.key, required this.data});

  final AppData data;

  @override
  State<PoliticsPage> createState() => _PoliticsPageState();
}

class _PoliticsPageState extends State<PoliticsPage> with AutomaticKeepAliveClientMixin {
  final _search = TextEditingController();
  String? _topic;
  bool? _passed;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final politics = widget.data.politics;
    final current = widget.data.current;
    final topic = politics.topics.contains(_topic) ? _topic : null;
    final polls = politics.search(text: _search.text, topic: topic, passed: _passed);
    final sessions = current.upcoming(DateTime.now()).take(3).toList();
    return CustomScrollView(
      key: const PageStorageKey('politics'),
      physics: const AlwaysScrollableScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          sliver: SliverList.list(
            children: [
              const Heading('Gerade im Gespräch'),
              const SizedBox(height: 10),
              Panel(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    for (final item in current.news.take(3)) _NewsTile(item),
                    ListTile(
                      dense: true,
                      title: const Text('Alle Meldungen', style: TextStyle(color: Palette.accent, fontSize: 15, fontWeight: FontWeight.w600)),
                      trailing: const Icon(Icons.chevron_right, color: Palette.accent),
                      onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => _NewsPage(current))),
                    ),
                  ],
                ),
              ),
              if (sessions.isNotEmpty)
                Panel(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(padding: EdgeInsets.fromLTRB(16, 6, 16, 2), child: Text('Nächste Sitzungen', style: titleText)),
                      for (final s in sessions) _SessionTile(s),
                    ],
                  ),
                ),
              const SizedBox(height: 14),
              const Heading(
                'Abstimmungen',
                info: [
                  ('Welche Abstimmungen', 'Namentliche Abstimmungen seit der Bundestagswahl 2025, wie abgeordnetenwatch.de sie erfasst. Die meisten Beschlüsse fallen per Handzeichen und fehlen hier, weil dabei keine Einzelstimmen erfasst werden.'),
                  ('Ablehnungen', 'Manchmal stimmt der Bundestag darüber ab, einen Antrag abzulehnen. Ein Ja ist dann ein Nein zum Antrag. Die App dreht das um und zeigt, wer für und gegen den Antrag selbst war.'),
                  ('Reihenfolge', 'Die Fraktionen stehen immer nach Größe geordnet, die größte zuerst.'),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'z. B. Rente, Wohnen, Klima',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(tooltip: 'Suche löschen', icon: const Icon(Icons.close), onPressed: () => setState(_search.clear)),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  ActionChip(
                    avatar: const Icon(Icons.label_outline, size: 18),
                    label: Text(topic ?? 'Alle Themen'),
                    onPressed: () => _pickTopic(politics.topics),
                  ),
                  for (final (label, value) in const [('Angenommen', true), ('Abgelehnt', false)])
                    FilterChip(
                      label: Text(label),
                      selected: _passed == value,
                      onSelected: (on) => setState(() => _passed = on ? value : null),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              const _Legend(),
              const SizedBox(height: 10),
              Text(polls.length == 1 ? '1 Abstimmung' : '${polls.length} Abstimmungen', style: mutedText),
              const SizedBox(height: 8),
              if (polls.isEmpty)
                const Panel(child: Text('Dazu gab es keine namentliche Abstimmung. Versuche ein allgemeineres Wort oder ein anderes Thema.')),
            ],
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          sliver: SliverList.builder(itemCount: polls.length, itemBuilder: (_, i) => PollCard(polls[i])),
        ),
      ],
    );
  }

  Future<void> _pickTopic(List<String> topics) async {
    // '' stands for all topics, null for closing the list without a choice
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => ListView(
        shrinkWrap: true,
        children: [
          for (final t in ['', ...topics])
            ListTile(
              title: Text(t.isEmpty ? 'Alle Themen' : t),
              trailing: (_topic ?? '') == t ? const Icon(Icons.check, color: Palette.accent) : null,
              onTap: () => Navigator.pop(context, t),
            ),
        ],
      ),
    );
    if (choice != null && mounted) setState(() => _topic = choice.isEmpty ? null : choice);
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 14,
    runSpacing: 4,
    children: [
      for (final side in Side.values)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 11, height: 11, decoration: BoxDecoration(color: _sideColors[side], borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 6),
            Flexible(child: Text(_sideNames[side]!, style: mutedText)),
          ],
        ),
    ],
  );
}

class _NewsTile extends StatelessWidget {
  const _NewsTile(this.item, {this.full = false});

  final NewsItem item;
  final bool full;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => openLink(context, item.url),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text([shortDate(item.date), item.topic, if (full && item.kind.isNotEmpty) item.kind].join(' · '), style: mutedText.copyWith(fontSize: 13)),
          const SizedBox(height: 2),
          Text(item.title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, height: 1.35)),
          if (full && item.text.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(item.text, style: mutedText)),
        ],
      ),
    ),
  );
}

class _SessionTile extends StatelessWidget {
  const _SessionTile(this.session);

  final Session session;

  @override
  Widget build(BuildContext context) => ListTile(
    dense: true,
    leading: Text(shortDate(session.date), style: mutedText),
    title: Text(session.committee, style: const TextStyle(fontSize: 15)),
    subtitle: Text([if (session.time.isNotEmpty) '${session.time} Uhr', if (session.public) 'öffentlich'].join(' · '), style: mutedText.copyWith(fontSize: 13)),
    trailing: const Icon(Icons.open_in_new, size: 17, color: Palette.muted),
    onTap: () => openLink(context, session.url),
  );
}

class _NewsPage extends StatelessWidget {
  const _NewsPage(this.current);

  final Current current;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Neues aus dem Bundestag')),
    body: ListView.separated(
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: current.news.length,
      separatorBuilder: (_, _) => const Divider(indent: 16, endIndent: 16),
      itemBuilder: (_, i) => _NewsTile(current.news[i], full: true),
    ),
  );
}

class PollCard extends StatelessWidget {
  const PollCard(this.poll, {super.key});

  final Poll poll;

  @override
  Widget build(BuildContext context) => Panel(
    onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => PollPage(poll))),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _PollHead(poll),
        const SizedBox(height: 6),
        Text(poll.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.35)),
        if (poll.inverted)
          const Padding(padding: EdgeInsets.only(top: 5), child: Text('Die Balken zeigen, wer für und gegen den Antrag war.', style: mutedText)),
        const SizedBox(height: 12),
        _PartyBars(poll),
      ],
    ),
  );
}

class _PollHead extends StatelessWidget {
  const _PollHead(this.poll);

  final Poll poll;

  @override
  Widget build(BuildContext context) {
    final sides = poll.total.sides(inverted: poll.inverted);
    return Wrap(
      spacing: 12,
      runSpacing: 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(longDate(poll.date), style: mutedText.copyWith(fontSize: 13)),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(poll.passed ? Icons.check : Icons.close, size: 17),
            const SizedBox(width: 4),
            Flexible(
              child: Text.rich(
                TextSpan(
                  text: poll.resultText,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                  children: [TextSpan(text: '  ${sides[Side.pro]} : ${sides[Side.contra]}', style: const TextStyle(color: Palette.muted, fontWeight: FontWeight.w500))],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _PartyBars extends StatelessWidget {
  const _PartyBars(this.poll);

  final Poll poll;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final party in poll.parties)
        if (party.key != 'fraktionslos')
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: MergeSemantics(
              child: Column(
                children: [
                  Row(
                    children: [
                      Text(party.name, style: const TextStyle(fontSize: 14.5)),
                      const SizedBox(width: 12),
                      Expanded(child: Text(poll.positionOf(party), textAlign: TextAlign.end, style: mutedText.copyWith(fontSize: 13))),
                    ],
                  ),
                  const SizedBox(height: 3),
                  _VoteBar(party.votes.sides(inverted: poll.inverted)),
                ],
              ),
            ),
          ),
    ],
  );
}

class _VoteBar extends StatelessWidget {
  const _VoteBar(this.sides);

  final Map<Side, int> sides;

  @override
  Widget build(BuildContext context) {
    final shown = [for (final s in Side.values) if (sides[s]! > 0) s];
    return ExcludeSemantics(
      child: SizedBox(
        height: 12,
        child: Row(
          children: [
            for (final s in shown)
              Expanded(
                flex: sides[s]!,
                child: Container(
                  margin: EdgeInsets.only(right: s == shown.last ? 0 : 2),
                  decoration: BoxDecoration(color: _sideColors[s], borderRadius: BorderRadius.circular(3)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class PollPage extends StatelessWidget {
  const PollPage(this.poll, {super.key});

  final Poll poll;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Abstimmung')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        _PollHead(poll),
        const SizedBox(height: 8),
        Text(poll.title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700, height: 1.3)),
        const SizedBox(height: 6),
        Text(poll.topics.join(' · '), style: mutedText),
        const SizedBox(height: 14),
        Text(poll.summary, style: const TextStyle(fontSize: 15.5, height: 1.5)),
        const SizedBox(height: 16),
        if (poll.explanation.isNotEmpty) Panel(border: const Color(0x668B9DFF), child: Text(poll.explanation, style: const TextStyle(height: 1.45))),
        const _Legend(),
        const SizedBox(height: 14),
        _PartyBars(poll),
        const SizedBox(height: 10),
        _Numbers(poll),
        const SizedBox(height: 12),
        LinkButton('Einzelne Abgeordnete auf abgeordnetenwatch.de', poll.url),
      ],
    ),
  );
}

class _Numbers extends StatelessWidget {
  const _Numbers(this.poll);

  final Poll poll;

  @override
  Widget build(BuildContext context) {
    TableRow row(String name, Votes votes, {bool bold = false}) {
      final sides = votes.sides(inverted: poll.inverted);
      final style = TextStyle(fontSize: 14, fontWeight: bold ? FontWeight.w700 : FontWeight.w400);
      return TableRow(
        children: [
          Padding(padding: const EdgeInsets.symmetric(vertical: 7), child: Text(name, style: style)),
          for (final s in Side.values)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Text('${sides[s]}', textAlign: TextAlign.end, style: style.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
            ),
        ],
      );
    }

    return Table(
      columnWidths: const {0: FlexColumnWidth(1.5)},
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      border: const TableBorder(horizontalInside: BorderSide(color: Palette.border)),
      children: [
        TableRow(
          children: [
            const Text('Fraktion', style: mutedText),
            for (final name in const ['dafür', 'dagegen', 'enthalten', 'fehlend']) Text(name, textAlign: TextAlign.end, style: mutedText.copyWith(fontSize: 12.5)),
          ],
        ),
        for (final p in poll.parties) row(p.name, p.votes),
        row('Zusammen', poll.total, bold: true),
      ],
    );
  }
}
