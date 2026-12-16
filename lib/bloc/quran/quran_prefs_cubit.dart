import 'package:equatable/equatable.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';

import '../../services/printed_mushaf.dart';
import '../../services/quran.dart';
import '../../services/quran_text.dart' show SimilarPart;
import '../../services/recitation.dart';

/// Where mutashabihat are looked for: the ayah's own surah plus the one
/// being memorised in Hifz, the surahs picked in [QuranPrefs.similarSurahs],
/// or the whole mushaf.
enum SimilarScope { surah, chosen, all }

/// Marks a [QuranPrefs._copy] argument that wasn't passed.
const _keep = Object();

final class QuranPrefs extends Equatable {
  const QuranPrefs({
    this.mushaf = Mushaf.uthmani,
    this.printed,
    this.style = MushafStyle.classic,
    this.tafsir,
    this.fontSize = defaultFontSize,
    this.reciter = AyahReciter.alafasy,
    this.similarOn = false,
    this.similarPart = SimilarPart.both,
    this.similarScope = SimilarScope.surah,
    this.similarSurahs = const {},
  });

  static const defaultFontSize = 26.0;
  static const comfortFontSize = 36.0;
  static const minFontSize = 20.0;
  static const maxFontSize = 56.0;

  final Mushaf mushaf;

  /// Pages drawn as in a printed mushaf; null for flowing text that the
  /// reading size applies to.
  final PrintedMushaf? printed;

  /// Paper and ornament palette. Classic follows the app light/dark theme.
  final MushafStyle style;

  /// Null until the user picks one; then [tafsirFor] stops following the
  /// app language.
  final TafsirSource? tafsir;
  final double fontSize;

  /// Voice for ayah-by-ayah listening in the mushaf.
  final AyahReciter reciter;

  /// Mutashabihat are marked on the page and listed on tap. Off by default
  /// so the mushaf reads clean.
  final bool similarOn;
  final SimilarPart similarPart;
  final SimilarScope similarScope;
  final Set<int> similarSurahs;

  /// Whether matches in [surah] count for an ayah of [from], while [hifz]
  /// is the surah being memorised.
  bool similarIn(int from, int surah, int hifz) => switch (similarScope) {
    SimilarScope.surah => surah == from || surah == hifz,
    SimilarScope.chosen => similarSurahs.contains(surah),
    SimilarScope.all => true,
  };

  TafsirSource tafsirFor(String language) =>
      tafsir ?? TafsirSource.defaultFor(language);

  QuranPrefs _copy({
    Mushaf? mushaf,
    Object? printed = _keep,
    MushafStyle? style,
    TafsirSource? tafsir,
    double? fontSize,
    AyahReciter? reciter,
    bool? similarOn,
    SimilarPart? similarPart,
    SimilarScope? similarScope,
    Set<int>? similarSurahs,
  }) => QuranPrefs(
    mushaf: mushaf ?? this.mushaf,
    printed: identical(printed, _keep)
        ? this.printed
        : printed as PrintedMushaf?,
    style: style ?? this.style,
    tafsir: tafsir ?? this.tafsir,
    fontSize: fontSize ?? this.fontSize,
    reciter: reciter ?? this.reciter,
    similarOn: similarOn ?? this.similarOn,
    similarPart: similarPart ?? this.similarPart,
    similarScope: similarScope ?? this.similarScope,
    similarSurahs: similarSurahs ?? this.similarSurahs,
  );

  @override
  List<Object?> get props => [
    mushaf,
    printed,
    style,
    tafsir,
    fontSize,
    reciter,
    similarOn,
    similarPart,
    similarScope,
    similarSurahs,
  ];
}

class QuranPrefsCubit extends HydratedCubit<QuranPrefs> {
  QuranPrefsCubit() : super(const QuranPrefs());

  void setMushaf(Mushaf mushaf) => emit(state._copy(mushaf: mushaf));

  void setPrinted(PrintedMushaf? printed) =>
      emit(state._copy(printed: printed));

  void setStyle(MushafStyle style) => emit(state._copy(style: style));

  void setTafsir(TafsirSource tafsir) => emit(state._copy(tafsir: tafsir));

  void setFontSize(double size) => emit(
    state._copy(
      fontSize: size.clamp(QuranPrefs.minFontSize, QuranPrefs.maxFontSize),
    ),
  );

  void setReciter(AyahReciter reciter) => emit(state._copy(reciter: reciter));

  void setSimilarOn(bool on) => emit(state._copy(similarOn: on));

  void setSimilarPart(SimilarPart part) => emit(state._copy(similarPart: part));

  void setSimilarScope(SimilarScope scope) =>
      emit(state._copy(similarScope: scope));

  void setSimilarSurahs(Set<int> surahs) =>
      emit(state._copy(similarSurahs: surahs));

  @override
  QuranPrefs? fromJson(Map<String, dynamic> json) => QuranPrefs(
    mushaf: Mushaf.values.asNameMap()[json['mushaf']] ?? Mushaf.uthmani,
    printed: PrintedMushaf.byName(json['printed'] as String?),
    style: MushafStyle.values.asNameMap()[json['style']] ?? MushafStyle.classic,
    tafsir: TafsirSource.values.asNameMap()[json['tafsir']],
    fontSize:
        (json['fontSize'] as num?)?.toDouble() ?? QuranPrefs.defaultFontSize,
    reciter: AyahReciter.byId(json['reciter'] as String?),
    similarOn: json['similarOn'] as bool? ?? false,
    similarPart:
        SimilarPart.values.asNameMap()[json['similarPart']] ?? SimilarPart.both,
    similarScope:
        SimilarScope.values.asNameMap()[json['similarScope']] ??
        SimilarScope.surah,
    similarSurahs: {
      for (final s in json['similarSurahs'] as List? ?? const [])
        if (s is int && s >= 1 && s <= 114) s,
    },
  );

  @override
  Map<String, dynamic> toJson(QuranPrefs state) => {
    'mushaf': state.mushaf.name,
    'printed': state.printed?.name,
    'style': state.style.name,
    'tafsir': state.tafsir?.name,
    'fontSize': state.fontSize,
    'reciter': state.reciter.id,
    'similarOn': state.similarOn,
    'similarPart': state.similarPart.name,
    'similarScope': state.similarScope.name,
    'similarSurahs': state.similarSurahs.toList(),
  };
}
