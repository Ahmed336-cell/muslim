import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/quran/hifz_cubit.dart';
import '../bloc/quran/quran_prefs_cubit.dart';
import '../data.dart';
import '../l10n/l10n.dart';
import '../services/quran_text.dart';
import '../theme.dart';
import 'common.dart';

/// Mutashabihat on/off, which end of the ayah to match, and where to look.
class SimilarSettings extends StatelessWidget {
  const SimilarSettings({super.key, this.showToggle = true});

  /// The review screen always uses the options, so it hides the switch.
  final bool showToggle;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final prefs = context.watch<QuranPrefsCubit>();
    final p = prefs.state;

    Widget chip(String label, bool on, VoidCallback onTap) => ChoiceChip(
      selected: on,
      showCheckmark: false,
      backgroundColor: Palette.card,
      selectedColor: Palette.greenSoft,
      side: BorderSide(color: on ? Palette.green : Palette.rule),
      label: Text(
        label,
        style: Fonts.body(
          13,
          color: on ? Palette.green : Palette.ink,
          weight: on ? FontWeight.w600 : FontWeight.w400,
        ),
      ),
      onSelected: (_) => onTap(),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showToggle)
          SwitchListTile.adaptive(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            value: p.similarOn,
            onChanged: prefs.setSimilarOn,
            title: Text(
              l.mutashabihat,
              style: Fonts.body(15, weight: FontWeight.w600),
            ),
            subtitle: Text(
              l.mutashabihatSub,
              style: Fonts.body(12.5, color: Palette.inkSoft),
            ),
          ),
        if (p.similarOn || !showToggle) ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (part, label) in [
                (SimilarPart.start, l.similarStart),
                (SimilarPart.end, l.similarEnd),
                (SimilarPart.both, l.similarBoth),
              ])
                chip(
                  label,
                  p.similarPart == part,
                  () => prefs.setSimilarPart(part),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (scope, label) in [
                (SimilarScope.surah, l.similarInSurah),
                (SimilarScope.chosen, l.similarInChosen),
                (SimilarScope.all, l.similarInAll),
              ])
                chip(
                  label,
                  p.similarScope == scope,
                  () => prefs.setSimilarScope(scope),
                ),
            ],
          ),
          if (p.similarScope == SimilarScope.chosen)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => _pickSurahs(context),
                icon: const Icon(Icons.checklist_rounded, size: 18),
                label: Text(l.chooseSurahs(context.n(p.similarSurahs.length))),
              ),
            ),
        ],
      ],
    );
  }

  Future<void> _pickSurahs(BuildContext context) async {
    final prefs = context.read<QuranPrefsCubit>();
    final picked = {...prefs.state.similarSurahs};
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: .7,
          maxChildSize: .95,
          builder: (context, controller) => ListView.builder(
            controller: controller,
            itemCount: surahs.length,
            itemBuilder: (context, i) => CheckboxListTile(
              value: picked.contains(i + 1),
              activeColor: Palette.green,
              title: Text(
                '${context.n(i + 1)}. ${context.surahName(surahs[i])}',
              ),
              onChanged: (on) {
                setState(() => on! ? picked.add(i + 1) : picked.remove(i + 1));
                prefs.setSimilarSurahs({...picked});
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Ayahs that open or close like [surah]:[ayah], each with the words it
/// shares softened so the words that differ stand out.
class SimilarAyahs extends StatelessWidget {
  const SimilarAyahs({
    super.key,
    required this.surah,
    required this.ayah,
    required this.onTap,
    this.part,
    this.keep,
  });

  final int surah;
  final int ayah;
  final ValueChanged<(int, int)> onTap;

  /// Override the reader's settings, e.g. to list only starred partners.
  final SimilarPart? part;
  final bool Function(int surah)? keep;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final p = context.watch<QuranPrefsCubit>().state;
    final hifz = context.select((HifzCubit c) => c.state.surah);
    return FutureBuilder(
      future: context.read<QuranText>().mutashabihat(),
      builder: (context, snap) {
        final m = snap.data;
        if (m == null) return const SizedBox.shrink();
        final list = m.of(
          surah,
          ayah,
          part ?? p.similarPart,
          keep ?? (s) => p.similarIn(surah, s, hifz),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 20),
            Caption('${l.mutashabihat} · ${context.n(list.length)}'),
            const SizedBox(height: 8),
            if (list.isEmpty)
              Text(l.noSimilar, style: Fonts.body(14, color: Palette.inkSoft))
            else
              for (final s in list) _item(context, s, p.fontSize * .8),
          ],
        );
      },
    );
  }

  Widget _item(BuildContext context, Similar s, double fs) {
    final words = s.ayah.text.split(' ');
    final from = s.start, to = words.length - s.end;
    final sura = surahs[s.ayah.surah - 1];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Palette.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: Palette.rule, width: .7),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onTap((s.ayah.surah, s.ayah.number)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.l.ayahRef(
                          context.isAr ? sura.arabic : sura.name,
                          context.n(s.ayah.number),
                        ),
                        style: Fonts.body(12.5, color: Palette.inkSoft),
                      ),
                    ),
                    Builder(
                      builder: (context) {
                        final other = (s.ayah.surah, s.ayah.number);
                        final on = context.select(
                          (HifzCubit c) =>
                              c.state.isTricky((surah, ayah), other),
                        );
                        return IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: context.l.markTricky,
                          isSelected: on,
                          icon: const Icon(Icons.star_border_rounded),
                          selectedIcon: const Icon(
                            Icons.star_rounded,
                            color: Color(0xFFE0A030),
                          ),
                          onPressed: () => context
                              .read<HifzCubit>()
                              .toggleTricky((surah, ayah), other),
                        );
                      },
                    ),
                  ],
                ),
                Text.rich(
                  TextSpan(
                    children: [
                      for (var i = 0; i < words.length; i++)
                        TextSpan(
                          text: i == 0 ? words[i] : ' ${words[i]}',
                          style: TextStyle(
                            color: i < from || i >= to
                                ? Palette.inkSoft
                                : Palette.green,
                          ),
                        ),
                    ],
                  ),
                  textDirection: TextDirection.rtl,
                  style: Fonts.mushaf(fs),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
