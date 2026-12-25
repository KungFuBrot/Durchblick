import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'poll_page.dart';
import 'profile.dart';
import 'texts.dart';
import 'ui.dart';

enum _View { all, mine, news }

class PoliticsPage extends StatefulWidget {
  const PoliticsPage({super.key, required this.data, required this.profile});

  final AppData data;
  final Profile profile;

  @override
  State<PoliticsPage> createState() => _PoliticsPageState();
}

class _PoliticsPageState extends State<PoliticsPage> with AutomaticKeepAliveClientMixin {
  final _search = TextEditingController();
  _View _view = _View.all;
  bool _choosing = false; // stay with the choice until it is finished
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
    final t = Texts.of(context);
    return ListenableBuilder(
      listenable: widget.profile,
      builder: (context, _) => CustomScrollView(
        key: PageStorageKey('politics${_view.name}$_choosing'), // the list starts at the top after choosing
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            sliver: SliverToBoxAdapter(
              child: Choice<_View>(
                selected: _view,
                options: {_View.all: t('Abstimmungen', 'Votes'), _View.mine: t('Für mich', 'For me'), _View.news: t('Aktuelles', 'News')},
                onChanged: (v) => setState(() => _view = v),
              ),
            ),
          ),
          ...switch (_view) {
            _View.all => _votes(t),
            _View.mine => _mine(t),
            _View.news => _news(t),
          },
        ],
      ),
    );
  }

  Widget _padded(List<Widget> children) =>
      SliverPadding(padding: const EdgeInsets.symmetric(horizontal: 16), sliver: SliverList.list(children: children));

  // ---------------------------------------------------------------- all votes

  List<Widget> _votes(Texts t) {
    final topic = widget.data.politics.topics.contains(_topic) ? _topic : null;
    final polls = widget.data.politics.search(text: _search.text, topic: topic, passed: _passed);
    final filters = [
      if (topic != null) (t.name(topic), () => _topic = null),
      if (_passed != null) (_passed! ? t('Angenommen', 'Passed') : t('Abgelehnt', 'Rejected'), () => _passed = null),
    ];
    return [
      _padded([
        TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: t('z. B. Rente, Wohnen, Klima', 'e.g. pension, housing, climate'),
            prefixIcon: const Icon(Icons.search),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_search.text.isNotEmpty)
                  IconButton(tooltip: t('Suche löschen', 'Clear search'), icon: const Icon(Icons.close), onPressed: () => setState(_search.clear)),
                IconButton(
                  tooltip: t('Filtern', 'Filter'),
                  icon: Badge(isLabelVisible: filters.isNotEmpty, smallSize: 8, child: const Icon(Icons.tune)),
                  onPressed: _pickFilter,
                ),
              ],
            ),
          ),
        ),
        if (filters.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Wrap(
              spacing: 8,
              children: [for (final (name, remove) in filters) InputChip(label: Text(name), onDeleted: () => setState(remove))],
            ),
          ),
        const SizedBox(height: 12),
        _Legend(count: polls.length),
        if (polls.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Panel(
              child: Text(t(
                'Dazu gab es keine namentliche Abstimmung. Versuche ein allgemeineres Wort oder ein anderes Thema.',
                'There was no roll-call vote on this. Try a more general word or another topic.',
              )),
            ),
          ),
      ]),
      _PollList(polls),
    ];
  }

  Future<void> _pickFilter() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => StatefulBuilder(
      builder: (context, update) {
        final t = Texts.of(context);
        final topics = widget.data.politics.topics.toList()..sort(t.compare);
        void set(VoidCallback change) {
          setState(change);
          update(() {});
        }

        final count = widget.data.politics.search(text: _search.text, topic: _topic, passed: _passed).length;
        return SheetBody(
          done: _showVotes(t, count),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t('Ergebnis', 'Result'), style: titleText),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final (name, value) in [(t('Alle', 'All'), null), (t('Angenommen', 'Passed'), true), (t('Abgelehnt', 'Rejected'), false)])
                    ChoiceChip(label: Text(name), selected: _passed == value, onSelected: (_) => set(() => _passed = value)),
                ],
              ),
              const SizedBox(height: 18),
              Text(t('Thema', 'Topic'), style: titleText),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final topic in topics)
                    ChoiceChip(label: Text(t.name(topic)), selected: _topic == topic, onSelected: (on) => set(() => _topic = on ? topic : null)),
                ],
              ),
            ],
          ),
        );
      },
    ),
  );

  // ---------------------------------------------------------------- what concerns me

  List<Widget> _mine(Texts t) {
    final chosen = widget.profile.chosen;
    final polls = widget.data.politics.search(groups: chosen);
    if (chosen.isEmpty || _choosing) {
      return [
        _padded([
          TraitPicker(widget.profile, intro: true, onTouched: () => _choosing = true),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: chosen.isEmpty ? null : () => setState(() => _choosing = false),
            child: Text(chosen.isEmpty ? t('Bitte etwas auswählen', 'Please choose something') : _showVotes(t, polls.length)),
          ),
          const SizedBox(height: 16),
        ]),
      ];
    }
    return [
      _padded([
        Panel(
          onTap: _editTraits,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t('Deine Auswahl', 'Your choice'), style: mutedText),
                    const SizedBox(height: 2),
                    Text([for (final x in traits) if (chosen.contains(x.key)) t(x.de, x.en)].join(', '), style: const TextStyle(fontWeight: FontWeight.w600, height: 1.35)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(t('Ändern', 'Change'), style: const TextStyle(color: Palette.accent, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        _Legend(count: polls.length),
      ]),
      _PollList(polls, groups: chosen),
    ];
  }

  Future<void> _editTraits() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => ListenableBuilder(
      listenable: widget.profile,
      builder: (context, child) => SheetBody(
        done: _showVotes(Texts.of(context), widget.data.politics.search(groups: widget.profile.chosen).length),
        child: child!,
      ),
      child: TraitPicker(widget.profile),
    ),
  );

  // ---------------------------------------------------------------- news

  List<Widget> _news(Texts t) {
    final current = widget.data.current;
    final sessions = current.upcoming(DateTime.now()).take(4).toList();
    return [
      _padded([
        if (!t.german) const Padding(padding: EdgeInsets.only(bottom: 12), child: Text('The Bundestag publishes its news in German only.', style: mutedText)),
        if (sessions.isNotEmpty) ...[
          Heading(t('Nächste Sitzungen', 'Next meetings')),
          const SizedBox(height: 8),
          Panel(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [for (final s in sessions) _SessionTile(s)]),
          ),
          const SizedBox(height: 8),
        ],
        Heading(t('Meldungen', 'Reports')),
      ]),
      SliverList.separated(
        itemCount: current.news.length,
        separatorBuilder: (_, _) => const Divider(indent: 16, endIndent: 16),
        itemBuilder: (_, i) => _NewsTile(current.news[i]),
      ),
      const SliverPadding(padding: EdgeInsets.only(bottom: 24)),
    ];
  }
}

String _showVotes(Texts t, int count) => count == 1 ? t('1 Abstimmung zeigen', 'Show 1 vote') : t('$count Abstimmungen zeigen', 'Show $count votes');

/// Votes below headings with the day.
class _PollList extends StatelessWidget {
  const _PollList(this.polls, {this.groups});

  final List<Poll> polls;
  final Set<String>? groups;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      sliver: SliverList.builder(
        itemCount: polls.length,
        itemBuilder: (context, i) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (i == 0 || polls[i].date != polls[i - 1].date)
              Padding(
                padding: const EdgeInsets.only(top: 14, bottom: 8),
                child: Semantics(header: true, child: Text(t.longDate(polls[i].date), style: mutedText.copyWith(fontWeight: FontWeight.w600))),
              ),
            PollCard(polls[i], groups: groups),
          ],
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    return Wrap(
      spacing: 14,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(count == 1 ? t('1 Abstimmung', '1 vote') : t('$count Abstimmungen', '$count votes'), style: mutedText.copyWith(fontWeight: FontWeight.w600)),
        for (final side in const [Side.pro, Side.contra, Side.abstain])
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              VoteMark(Position(side, 1), size: 15),
              const SizedBox(width: 5),
              Flexible(child: Text(sideName(side, t), style: mutedText.copyWith(fontSize: 13))),
            ],
          ),
      ],
    );
  }
}

/// "What applies to you?" - used in "For me" and as a sheet.
class TraitPicker extends StatelessWidget {
  const TraitPicker(this.profile, {super.key, this.intro = false, this.onTouched});

  final Profile profile;
  final bool intro;
  final VoidCallback? onTouched;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    return ListenableBuilder(
      listenable: profile,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t('Was trifft auf dich zu?', 'What applies to you?'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(
            intro
                ? t(
                    'Du siehst dann nur Abstimmungen, die dich voraussichtlich betreffen, mit einer kurzen neutralen Einordnung.',
                    'You then see only votes that probably concern you, each with a short neutral note.',
                  )
                : t('Du kannst mehreres wählen.', 'You can choose several.'),
            style: mutedText,
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 2,
            children: [
              for (final x in traits)
                FilterChip(
                  avatar: profile.chosen.contains(x.key) ? null : Icon(x.icon, size: 18),
                  label: Text(t(x.de, x.en)),
                  selected: profile.chosen.contains(x.key),
                  onSelected: (_) {
                    onTouched?.call();
                    profile.toggle(x.key);
                  },
                ),
            ],
          ),
          const SizedBox(height: 10),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t('Auf diesem Gerät merken', 'Remember on this device')),
            subtitle: Text(
              t('Sonst ist die Auswahl beim Schließen weg. Gesendet wird sie nie.', 'Otherwise the choice is gone when you close the app. It is never sent.'),
              style: mutedText,
            ),
            value: profile.remember,
            onChanged: (on) => profile.remember = on,
          ),
          if (profile.chosen.isNotEmpty) TextButton(onPressed: profile.clear, child: Text(t('Auswahl löschen', 'Clear choice'))),
        ],
      ),
    );
  }
}

class _NewsTile extends StatelessWidget {
  const _NewsTile(this.item);

  final NewsItem item;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    return InkWell(
      onTap: () => openLink(context, item.url),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${t.shortDate(item.date)} · ${t.name(item.topic)}', style: mutedText.copyWith(fontSize: 13)),
            const SizedBox(height: 3),
            Text(item.title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, height: 1.35)),
          ],
        ),
      ),
    );
  }
}

class _SessionTile extends StatelessWidget {
  const _SessionTile(this.session);

  final Session session;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    return ListTile(
      dense: true,
      leading: SizedBox(width: 48, child: Text(t.shortDate(session.date), style: mutedText)),
      title: Text(t.name(session.committee), style: const TextStyle(fontSize: 15)),
      subtitle: Text(
        [if (session.time.isNotEmpty) t('${session.time} Uhr', session.time), if (session.public) t('öffentlich', 'open to the public')].join(' · '),
        style: mutedText.copyWith(fontSize: 13),
      ),
      trailing: const Icon(Icons.open_in_new, size: 17, color: Palette.muted),
      onTap: () => openLink(context, session.url),
    );
  }
}
