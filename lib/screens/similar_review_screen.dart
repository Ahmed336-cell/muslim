import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/quran/hifz_cubit.dart';
import '../bloc/quran/quran_prefs_cubit.dart';
import '../bloc/quran/recite_cubit.dart';
import '../data.dart';
import '../l10n/l10n.dart';
import '../services/quran_text.dart';
import '../theme.dart';
import '../widgets/mushaf_frame.dart';
import '../widgets/mutashabihat.dart';
import 'hifz_screen.dart' show ReciteBar, reciteMarkStyle;
import 'mushaf_screen.dart';

/// Goes through ayahs that open or close like others, one at a time, with
/// the words that tell them apart covered until revealed or recited.
class SimilarReviewScreen extends StatefulWidget {
  const SimilarReviewScreen({super.key});

  static Route<void> route() => MaterialPageRoute(
    settings: const RouteSettings(name: 'similar_review'),
    builder: (_) => const SimilarReviewScreen(),
  );

  @override
  State<SimilarReviewScreen> createState() => _SimilarReviewScreenState();
}

class _SimilarReviewScreenState extends State<SimilarReviewScreen> {
  late final ReciteCubit _recite = context.read<ReciteCubit>();
  Mutashabihat? _index;
  List<SimilarCard>? _deck;
  Object? _deckFor;
  int _at = 0;
  bool _revealed = false;

  /// Review only the pairs starred as mixed up.
  bool _trickyOnly = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _recite.clear());
    context.read<QuranText>().mutashabihat().then((m) {
      if (mounted) setState(() => _index = m);
    }, onError: (Object _) {});
  }

  @override
  void dispose() {
    _recite.clear();
    super.dispose();
  }

  void _go(int at) {
    _recite.clear();
    setState(() {
      _at = at;
      _revealed = false;
    });
  }

  /// Rebuilt only when the scope, part or Hifz surah changes.
  List<SimilarCard>? _cards(QuranPrefs p, int hifz, HifzState h) {
    final index = _index;
    if (index == null) return null;
    final key = _trickyOnly
        ? h.tricky
        : (p.similarScope, p.similarPart, p.similarSurahs, hifz);
    if (key != _deckFor) {
      _deckFor = key;
      _at = 0;
      _revealed = false;
      if (_trickyOnly) {
        final pairs = h.trickyAyahs;
        _deck = [
          for (final (s, n) in pairs.keys.toList()..sort(_byPlace))
            if (index.card(
                  s,
                  n,
                  SimilarPart.both,
                  _partnerSurahs(pairs[(s, n)]!).contains,
                )
                case final card?)
              card,
        ];
        return _deck;
      }
      _deck = index.deck(
        switch (p.similarScope) {
          SimilarScope.surah => [hifz],
          SimilarScope.chosen => p.similarSurahs.toList()..sort(),
          SimilarScope.all => [for (var s = 1; s <= surahs.length; s++) s],
        },
        p.similarPart,
        (from, s) => p.similarIn(from, s, hifz),
      );
    }
    return _deck;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final prefs = context.watch<QuranPrefsCubit>().state;
    final h = context.watch<HifzCubit>().state;
    final hifz = h.surah;
    final deck = _cards(prefs, hifz, h);

    return Scaffold(
      appBar: AppBar(title: Text(l.similarReview)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilterChip(
              selected: _trickyOnly,
              avatar: const Icon(Icons.star_rounded, color: Color(0xFFE0A030)),
              label: Text(l.trickyPairs(context.n(h.tricky.length))),
              onSelected: (on) => setState(() {
                _trickyOnly = on;
                _deckFor = null;
                _recite.clear();
              }),
            ),
          ),
          const SizedBox(height: 8),
          if (!_trickyOnly) ...[
            const SimilarSettings(showToggle: false),
            const SizedBox(height: 16),
          ],
          if (deck == null)
            const Center(child: CircularProgressIndicator())
          else if (deck.isEmpty)
            Text(
              _trickyOnly ? l.noTricky : l.noSimilar,
              style: Fonts.body(14, color: Palette.inkSoft),
            )
          else
            ..._card(
              context,
              deck,
              deck[_at.clamp(0, deck.length - 1)],
              h.trickyAyahs,
            ),
        ],
      ),
    );
  }

  List<Widget> _card(
    BuildContext context,
    List<SimilarCard> deck,
    SimilarCard card,
    Map<(int, int), Set<(int, int)>> tricky,
  ) {
    final l = context.l;
    final a = card.ayah;
    final sura = surahs[a.surah - 1];
    final colors = MushafColors.watch(context);
    final fs = context.select((QuranPrefsCubit c) => c.state.fontSize);
    final recite = context.watch<ReciteCubit>().state;
    final marks = recite.phase == RecitePhase.done
        ? recite.result?.marks
        : null;
    final words = a.text.split(' ');
    final hiddenFrom = card.start, hiddenTo = words.length - card.end;

    return [
      Row(
        children: [
          IconButton(
            tooltip: l.previousTip,
            onPressed: _at > 0 ? () => _go(_at - 1) : null,
            icon: const Icon(Icons.navigate_before_rounded),
          ),
          Expanded(
            child: Text(
              '${context.n(_at + 1)} / ${context.n(deck.length)}',
              textAlign: TextAlign.center,
              style: Fonts.body(14, weight: FontWeight.w600),
            ),
          ),
          IconButton(
            tooltip: l.nextTip,
            onPressed: _at < deck.length - 1 ? () => _go(_at + 1) : null,
            icon: const Icon(Icons.navigate_next_rounded),
          ),
        ],
      ),
      MushafFrame(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l.ayahRef(
                context.isAr ? sura.arabic : sura.name,
                context.n(a.number),
              ),
              textAlign: TextAlign.center,
              style: Fonts.body(13, color: colors.green),
            ),
            const SizedBox(height: 6),
            Text.rich(
              TextSpan(
                children: [
                  for (var i = 0; i < words.length; i++)
                    TextSpan(
                      text: i < words.length - 1 ? '${words[i]} ' : words[i],
                      style: marks != null
                          ? reciteMarkStyle(marks[(a.number, i)], colors.green)
                          : !_revealed && i >= hiddenFrom && i < hiddenTo
                          ? TextStyle(
                              color: Colors.transparent,
                              backgroundColor: colors.band,
                            )
                          : null,
                    ),
                ],
              ),
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              textScaler: TextScaler.noScaling,
              style: Fonts.mushaf(fs, color: colors.ink),
            ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      Text(
        l.similarAlsoIn(context.n(card.matches)),
        textAlign: TextAlign.center,
        style: Fonts.body(12.5, color: Palette.inkSoft),
      ),
      if (!_revealed) ...[
        const SizedBox(height: 4),
        Text(
          l.similarReviewHint,
          textAlign: TextAlign.center,
          style: Fonts.body(12.5, color: Palette.inkSoft),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: () => setState(() => _revealed = true),
          icon: const Icon(Icons.visibility_outlined, size: 20),
          label: Text(l.similarReveal),
        ),
      ],
      const SizedBox(height: 12),
      ReciteBar([a], key: ValueKey((a.surah, a.number))),
      if (_revealed)
        SimilarAyahs(
          surah: a.surah,
          ayah: a.number,
          part: _trickyOnly ? SimilarPart.both : null,
          keep: _trickyOnly
              ? _partnerSurahs(tricky[(a.surah, a.number)] ?? const {}).contains
              : null,
          onTap: (r) => Navigator.push(
            context,
            MushafScreen.route(r.$1, ayah: r.$2, highlight: true),
          ),
        ),
    ];
  }
}

int _byPlace((int, int) a, (int, int) b) =>
    a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2;

Set<int> _partnerSurahs(Set<(int, int)> partners) => {
  for (final (s, _) in partners) s,
};
