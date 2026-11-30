import 'dart:convert';
import 'dart:io' show gzip;

import 'package:flutter/services.dart';

import 'quran.dart';

/// The whole Quran in every [Mushaf] script, bundled with the app so reading
/// never waits on the network.
class QuranText {
  QuranText({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  static const _dir = 'assets/quran';

  final AssetBundle _bundle;
  Future<_Meta>? _meta;
  final _texts = <Mushaf, Future<List<String>>>{};
  final _ready = <Mushaf, _Edition>{};

  /// Loads [mushaf] ahead of time; later calls return at once.
  Future<void> preload(Mushaf mushaf) => _edition(mushaf);

  /// [page] if [mushaf] is already in memory, without waiting a frame.
  MushafPage? pageNow(int page, Mushaf mushaf) => _ready[mushaf]?.page(page);

  Future<MushafPage> page(int page, Mushaf mushaf) async =>
      (await _edition(mushaf)).page(page);

  Future<Ayah> ayah(int surah, int ayah, Mushaf mushaf) async =>
      (await _edition(mushaf)).ayah(surah, ayah);

  /// Ayahs whose plain text contains [query], ignoring diacritics and the
  /// common spelling variants of alef, ya and ta marbuta. Ayahs come back in
  /// the plain script so [QuranMatch.start] indexes into [Ayah.text].
  Future<QuranSearch> search(String query, {int limit = 100}) async {
    final q = foldArabic(query).trim().replaceAll(RegExp(r'\s+'), ' ');
    if (q.length < 2) return const QuranSearch(0, []);
    final edition = await _edition(Mushaf.plain);
    final folded = edition.folded ??= [
      for (var i = 0; i < edition.texts.length; i++)
        foldArabic(edition._ayah(i).text),
    ];
    var total = 0;
    final matches = <QuranMatch>[];
    for (var i = 0; i < folded.length; i++) {
      final at = folded[i].indexOf(q);
      if (at < 0) continue;
      total++;
      if (matches.length < limit) {
        matches.add(QuranMatch(edition._ayah(i), at, q.length));
      }
    }
    return QuranSearch(total, matches);
  }

  /// The ayah a spoken transcript is reading, or null when the words are
  /// too short or fit more than one place equally.
  Future<Ayah?> locate(String transcript) async =>
      (await locateSpan(transcript))?.start;

  /// Where [transcript] sits. [VerseSpan.end] is a later ayah when the
  /// clip crosses a verse boundary. A phrase that occurs in several
  /// places (the basmalah, the refrain of ar-Rahman) stays null.
  Future<VerseSpan?> locateSpan(String transcript) async {
    final edition = await _edition(Mushaf.plain);
    final stream = edition.stream ??= _WordStream.of(edition);
    final hit = stream.align(_spokenWords(transcript));
    if (hit == null) return null;
    return VerseSpan(edition._ayah(hit.$1), edition._ayah(hit.$2));
  }

  Future<Mutashabihat>? _similar;

  /// The mutashabihat index, built on first use.
  Future<Mutashabihat> mutashabihat() async {
    try {
      return await (_similar ??= _buildSimilar());
    } catch (_) {
      _similar = null;
      rethrow;
    }
  }

  Future<Mutashabihat> _buildSimilar() async {
    final plain = await _edition(Mushaf.plain);
    final simple = await _edition(Mushaf.simple);
    var curated = const <int, Set<int>>{};
    try {
      curated = curatedPairs(
        jsonDecode(await _bundle.loadString('$_dir/mutashabihat.json')),
      );
    } catch (_) {} // Matching by shared words still works without it.
    return Mutashabihat._(plain, simple, curated);
  }

  Future<_Edition> _edition(Mushaf mushaf) async {
    final ready = _ready[mushaf];
    if (ready != null) return ready;
    try {
      final meta = await (_meta ??= _loadMeta());
      final texts = await (_texts[mushaf] ??= _loadTexts(mushaf));
      return _ready[mushaf] ??= _Edition(mushaf, meta, texts);
    } catch (_) {
      _meta = null;
      _texts.remove(mushaf);
      rethrow;
    }
  }

  Future<_Meta> _loadMeta() async =>
      _Meta(jsonDecode(await _bundle.loadString('$_dir/meta.json')) as Map);

  Future<List<String>> _loadTexts(Mushaf mushaf) async {
    final data = await _bundle.load('$_dir/${mushaf.edition}.txt.gz');
    final bytes = gzip.decode(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    final texts = utf8.decode(bytes).split('\n');
    if (texts.length != _Meta.ayahCount) throw const FormatException();
    return texts;
  }
}

class QuranMatch {
  const QuranMatch(this.ayah, this.start, this.length);

  final Ayah ayah;
  final int start;
  final int length;
}

class QuranSearch {
  const QuranSearch(this.total, this.matches);

  /// Every matching ayah, even beyond [matches].
  final int total;
  final List<QuranMatch> matches;
}

final _diacritics = RegExp(
  '[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]',
);

const _folds = {
  'أ': 'ا', 'إ': 'ا', 'آ': 'ا', 'ٱ': 'ا', 'ى': 'ي', 'ئ': 'ي', 'ة': 'ه', //
  'ؤ': 'و',
};

/// Arabic folded for matching. Only drops marks, so text without them keeps
/// its length and offsets.
String foldArabic(String s) => s
    .replaceAll(_diacritics, '')
    .replaceAllMapped(RegExp('[أإآٱىئةؤ]'), (m) => _folds[m[0]]!);

final _nonArabic = RegExp(r'[^\u0621-\u064A\s]');

const _bismillahWords = ['بسم', 'الله', 'الرحمن', 'الرحيم'];

/// Start and end ayah of one recited passage. They are the same ayah when
/// the clip stays inside a single verse.
class VerseSpan {
  const VerseSpan(this.start, this.end);

  final Ayah start;
  final Ayah end;
}

List<String> _tokens(String text) {
  final spoken = foldArabic(
    text,
  ).replaceAll(_nonArabic, ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  return [
    for (final w in spoken.split(' '))
      if (w.length >= 2) w,
  ];
}

List<String> _spokenWords(String transcript) {
  final words = _tokens(transcript);
  if (words.length >= 7 &&
      words[0] == _bismillahWords[0] &&
      words[1] == _bismillahWords[1] &&
      words[2] == _bismillahWords[2] &&
      words[3] == _bismillahWords[3]) {
    return words.sublist(4);
  }
  return words;
}

class _WordStream {
  _WordStream(this.words, this.ayahOf, this._grams);

  final List<String> words;
  final List<int> ayahOf;
  final Map<int, Map<String, List<int>>> _grams;

  static _WordStream of(_Edition edition) {
    final words = <String>[];
    final ayahOf = <int>[];
    for (var i = 0; i < edition.texts.length; i++) {
      for (final word in _tokens(edition._ayah(i).text)) {
        words.add(word);
        ayahOf.add(i);
      }
    }
    final grams = <int, Map<String, List<int>>>{};
    for (final n in const [3, 4, 5]) {
      final table = <String, List<int>>{};
      for (var i = 0; i + n <= words.length; i++) {
        final key = words.sublist(i, i + n).join(' ');
        (table[key] ??= []).add(i);
      }
      grams[n] = table;
    }
    return _WordStream(words, ayahOf, grams);
  }

  /// Ayah indexes `(start, end)` into the edition, or null on a tie.
  (int, int)? align(List<String> query) {
    if (query.length < 3) return null;
    final width = query.length >= 8
        ? 5
        : query.length >= 5
        ? 4
        : 3;
    final votes = <int, int>{};
    var grams = 0;
    for (var q = 0; q + width <= query.length; q++) {
      final hits = _grams[width]![query.sublist(q, q + width).join(' ')];
      if (hits == null) continue;
      grams++;
      for (final pos in hits) {
        votes[pos - q] = (votes[pos - q] ?? 0) + 1;
      }
    }
    if (grams == 0 || votes.isEmpty) return null;
    final possible = query.length - width + 1;
    var start = 0;
    var best = 0;
    var second = 0;
    votes.forEach((at, score) {
      if (score > best) {
        second = best;
        best = score;
        start = at;
      } else if (score == best) {
        second = score;
      } else if (score > second) {
        second = score;
      }
    });
    if (best < 1 || best == second) return null;
    // A clean clip matches most grams. One exact stretch in a misheard
    // transcript stays under 0.34, but still counts when it leads by 2x.
    final margin = best >= 3 && best >= second * 2;
    if (best / possible < 0.34 && !margin) return null;
    if (start < 0 || start >= words.length) return null;
    final end = start + query.length - 1;
    final last = end < words.length ? end : words.length - 1;
    return (ayahOf[start], ayahOf[last]);
  }
}

class _Meta {
  _Meta(Map json)
    : page = List<int>.from(json['page'] as List),
      juz = List<int>.from(json['juz'] as List),
      sajda = Set<int>.from(json['sajda'] as List) {
    final counts = List<int>.from(json['counts'] as List);
    var at = 0;
    for (var s = 0; s < counts.length; s++) {
      surahStart.add(at);
      for (var n = 1; n <= counts[s]; n++) {
        surahOf.add(s + 1);
        numberOf.add(n);
      }
      at += counts[s];
    }
    for (var i = 0; i < page.length; i++) {
      if (i == 0 || page[i] != page[i - 1]) pageStart.add(i);
    }
    pageStart.add(page.length);
    if (page.length != ayahCount || surahOf.length != ayahCount) {
      throw const FormatException();
    }
  }

  static const ayahCount = 6236;

  final List<int> page;
  final List<int> juz;
  final Set<int> sajda;
  final surahStart = <int>[];
  final surahOf = <int>[];
  final numberOf = <int>[];

  int ayahsIn(int surah) =>
      (surah < surahStart.length ? surahStart[surah] : ayahCount) -
      surahStart[surah - 1];

  /// Index of the first ayah of each page, plus the end.
  final pageStart = <int>[];
}

class _Edition {
  _Edition(this.mushaf, this.meta, this.texts);

  final Mushaf mushaf;
  final _Meta meta;
  final List<String> texts;
  final _pages = <int, MushafPage>{};

  /// [texts] folded by [foldArabic], built on the first search.
  List<String>? folded;

  /// Word stream for [QuranText.locateSpan], built on the first locate.
  _WordStream? stream;

  MushafPage page(int number) => _pages[number] ??= MushafPage(
    number: number,
    mushaf: mushaf,
    ayahs: [
      for (var i = meta.pageStart[number - 1]; i < meta.pageStart[number]; i++)
        _ayah(i),
    ],
  );

  Ayah ayah(int surah, int number) =>
      _ayah(meta.surahStart[surah - 1] + number - 1);

  Ayah _ayah(int i) {
    final surah = meta.surahOf[i];
    final n = meta.numberOf[i];
    var text = texts[i].replaceAll('\ufeff', '').trim();
    if (n == 1 && surah != 1 && surah != 9) text = stripBismillah(text);
    text = stripSajdaMark(text);
    return Ayah(
      surah: surah,
      number: n,
      text: text,
      page: meta.page[i],
      juz: meta.juz[i],
      sajda: meta.sajda.contains(i),
    );
  }
}

/// Which end of an ayah must match another for the two to count as
/// mutashabihat.
enum SimilarPart { start, end, both }

/// An ayah that opens or closes like another; [start] and [end] count the
/// words the two share at each end.
class Similar {
  const Similar(this.ayah, this.start, this.end);

  /// In [Mushaf.simple], which splits into the same words as the index.
  final Ayah ayah;
  final int start;
  final int end;
}

/// An ayah to recall: its first [start] and last [end] words are shared
/// with [matches] other ayahs; the words between are what tells it apart.
class SimilarCard {
  const SimilarCard(this.ayah, this.start, this.end, this.matches);

  /// In [Mushaf.simple].
  final Ayah ayah;
  final int start;
  final int end;
  final int matches;
}

/// Ayahs grouped by how they open and close, built from the bundled text so
/// it works offline.
/// Two sources: ayahs whose first or last 3 folded words are the same, plus
/// the hand-picked pairs in [curatedPairs] that the word rule misses.
class Mutashabihat {
  Mutashabihat._(this._plain, this._simple, this._curated) {
    for (var i = 0; i < _plain.texts.length; i++) {
      final w = foldArabic(_plain._ayah(i).text).split(' ');
      _words.add(w);
      (_starts[_key(w, true)] ??= []).add(i);
      (_ends[_key(w, false)] ??= []).add(i);
    }
  }

  static const _n = 3;

  final _Edition _plain;
  final _Edition _simple;

  /// Ayah index to hand-picked similar ayah indexes, both ways.
  final Map<int, Set<int>> _curated;
  final _words = <List<String>>[];
  final _starts = <String, List<int>>{};
  final _ends = <String, List<int>>{};

  static String _key(List<String> w, bool start) =>
      (start ? w.take(_n) : w.skip(w.length > _n ? w.length - _n : 0)).join(
        ' ',
      );

  int _index(int surah, int ayah) =>
      _plain.meta.surahStart[surah - 1] + ayah - 1;

  Iterable<int> _matches(
    int i,
    SimilarPart part,
    bool Function(int surah) keep,
  ) {
    final w = _words[i];
    return {
      if (part != SimilarPart.end) ..._starts[_key(w, true)]!,
      if (part != SimilarPart.start) ..._ends[_key(w, false)]!,
      // A hand-picked pair may differ at both ends; under "beginnings" or
      // "endings" it needs two shared words at that end.
      for (final j in _curated[i] ?? const <int>{})
        if (part == SimilarPart.both ||
            (part == SimilarPart.start
                    ? _shared(w, _words[j])
                    : _sharedEnd(w, _words[j])) >=
                2)
          j,
    }.where((j) => j != i && keep(_plain.meta.surahOf[j]));
  }

  /// Whether [surah]:[ayah] has any match in a surah [keep] accepts.
  bool has(int surah, int ayah, SimilarPart part, bool Function(int) keep) =>
      _matches(_index(surah, ayah), part, keep).isNotEmpty;

  /// Matches for [surah]:[ayah] in mushaf order.
  List<Similar> of(
    int surah,
    int ayah,
    SimilarPart part,
    bool Function(int) keep,
  ) {
    final i = _index(surah, ayah);
    final a = _words[i];
    return [
      for (final j in _matches(i, part, keep).toList()..sort())
        Similar(
          _simple._ayah(j),
          _shared(a, _words[j]),
          _sharedEnd(a, _words[j]),
        ),
    ];
  }

  /// Ayahs of [surahs] to review: each shares an opening or close with an
  /// ayah in a surah [keep] accepts (given the reviewed ayah's surah) yet
  /// differs somewhere, so there is something to recall.
  List<SimilarCard> deck(
    Iterable<int> surahs,
    SimilarPart part,
    bool Function(int from, int surah) keep,
  ) => [
    for (final s in surahs)
      for (var n = 1; n <= _plain.meta.ayahsIn(s); n++)
        if (card(s, n, part, (t) => keep(s, t)) case final card?) card,
  ];

  /// [surah]:[n] as a review card against matches in surahs [keep]
  /// accepts, or null when nothing tells it apart.
  SimilarCard? card(
    int surah,
    int n,
    SimilarPart part,
    bool Function(int) keep,
  ) {
    final matches = of(surah, n, part, keep);
    if (matches.isEmpty) return null;
    var start = 0, end = 0;
    for (final m in matches) {
      if (part != SimilarPart.end && m.start > start) start = m.start;
      if (part != SimilarPart.start && m.end > end) end = m.end;
    }
    final words = _words[_index(surah, n)].length;
    if (start + end >= words) return null;
    return SimilarCard(_simple.ayah(surah, n), start, end, matches.length);
  }

  static int _sharedEnd(List<String> a, List<String> b) =>
      _shared(a.reversed.toList(), b.reversed.toList());

  static int _shared(List<String> a, List<String> b) {
    var n = 0;
    while (n < a.length && n < b.length && a[n] == b[n]) {
      n++;
    }
    return n;
  }
}

/// Reads the hand-picked mutashabihat of github.com/Waqar144/Quran_Mutashabihat_Data
/// (CC0): per juz, `{"src": {"ayah": a}, "muts": [{"ayah": b}]}` where an
/// ayah is a 0-based index over the whole Quran, or a list of consecutive
/// ones when the likeness runs across ayahs. Those are paired in order.
Map<int, Set<int>> curatedPairs(Object? json) {
  List<int> ayahs(Object? a) => [
    for (final x in a is List ? a : [a])
      if (x is int && x >= 0 && x < _Meta.ayahCount) x,
  ];
  final pairs = <int, Set<int>>{};
  void link(int a, int b) {
    if (a == b) return;
    (pairs[a] ??= {}).add(b);
    (pairs[b] ??= {}).add(a);
  }

  for (final juz in (json as Map).values) {
    for (final e in juz as List) {
      final src = ayahs((e as Map)['src']?['ayah']);
      for (final m in e['muts'] as List? ?? const []) {
        final mut = ayahs((m as Map)['ayah']);
        for (var k = 0; k < src.length && k < mut.length; k++) {
          link(src[k], mut[k]);
        }
      }
    }
  }
  return pairs;
}
