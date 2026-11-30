import 'package:flutter_test/flutter_test.dart';
import 'package:muslim/bloc/quran/hifz_cubit.dart';
import 'package:muslim/services/quran_text.dart';

import 'helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('finds ayahs that open or close alike', () async {
    final m = await QuranText().mutashabihat();
    bool all(int _) => true;
    final refs = [
      for (final s in m.of(55, 13, SimilarPart.both, all))
        (s.ayah.surah, s.ayah.number),
    ];
    // فبأي آلاء ربكما تكذبان repeats through ar-Rahman.
    expect(refs, hasLength(30));
    expect(refs, contains((55, 16)));
    expect(refs, isNot(contains((55, 13))));

    // 2:5 and 31:5 open identically: أولئك على هدى من ربهم.
    final starts = m.of(2, 5, SimilarPart.start, all);
    final luqman = starts.firstWhere((s) => s.ayah.surah == 31);
    expect(luqman.ayah.number, 5);
    expect(luqman.start, greaterThanOrEqualTo(3));
    expect(m.of(2, 5, SimilarPart.start, (s) => s == 2), isEmpty);
    expect(m.has(2, 5, SimilarPart.start, all), isTrue);
  });

  test('review deck hides the words that tell ayahs apart', () async {
    final m = await QuranText().mutashabihat();
    final deck = m.deck([55], SimilarPart.both, (from, s) => s == from);
    // The refrain is identical every time, so nothing to recall there.
    expect(deck.any((c) => c.ayah.number == 13), isFalse);

    final cards = m.deck([2], SimilarPart.start, (_, _) => true);
    expect(cards, isNotEmpty);
    // 2:5 is word for word 31:5.
    expect(cards.any((c) => c.ayah.number == 5), isFalse);
    for (final c in cards) {
      expect(c.end, 0);
      expect(c.start, inInclusiveRange(1, c.ayah.text.split(' ').length - 1));
    }
  });

  test('tricky pairs are order-free and persist', () {
    useMemoryStorage();
    HifzCubit()
      ..toggleTricky((3, 84), (2, 136))
      ..toggleTricky((2, 1), (2, 2))
      ..toggleTricky((2, 2), (2, 1));
    final h = HifzCubit().state;
    expect(h.tricky, {'2:136|3:84'});
    expect(h.isTricky((3, 84), (2, 136)), isTrue);
    expect(h.trickyAyahs, {
      (2, 136): {(3, 84)},
      (3, 84): {(2, 136)},
    });
    expect(
      HifzCubit().fromJson({
        'tricky': ['x', '1:1|1:2'],
      })?.tricky,
      {'1:1|1:2'},
    );
  });

  test('reads hand-picked pairs both ways, in order across ayahs', () {
    final pairs = curatedPairs({
      '1': [
        {
          'src': {'ayah': 9},
          'muts': [
            {'ayah': 1162},
            {'ayah': 99999},
          ],
        },
        {
          'src': {
            'ayah': [53, 54],
          },
          'muts': [
            {
              'ayah': [128, 129],
            },
          ],
          'ctx': 2,
        },
      ],
    });
    expect(pairs[9], {1162});
    expect(pairs[1162], {9});
    expect(pairs[53], {128});
    expect(pairs[54], {129});
    expect(pairs.containsKey(99999), isFalse);
  });

  test('bundled hand-picked pairs add what the word rule misses', () async {
    final m = await QuranText().mutashabihat();
    bool all(int _) => true;
    // الذين ينقضون عهد الله / والذين ينقضون عهد الله: the و hides it from
    // the word rule, the hand-picked list has it.
    final both = m.of(2, 27, SimilarPart.both, all);
    expect(both.map((s) => (s.ayah.surah, s.ayah.number)), contains((13, 25)));
    final starts = m.of(2, 27, SimilarPart.start, all);
    expect(
      starts.map((s) => (s.ayah.surah, s.ayah.number)),
      isNot(contains((13, 25))),
    );
  });
}
