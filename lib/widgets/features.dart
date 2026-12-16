import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/clock_cubit.dart';
import '../bloc/friday_cubit.dart';
import '../bloc/prayer_times/prayer_times_bloc.dart';
import '../bloc/tab_cubit.dart';
import '../l10n/l10n.dart';
import '../screens/azkar_screen.dart';
import '../screens/books_screen.dart';
import '../screens/calendar_screen.dart';
import '../screens/duas_screen.dart';
import '../screens/fasting_screen.dart';
import '../screens/friday_screen.dart';
import '../screens/hifz_screen.dart';
import '../screens/hadith_screen.dart';
import '../screens/hisn_screen.dart';
import '../screens/khatmah_screen.dart';
import '../screens/kids_screen.dart';
import '../screens/lesson_screen.dart';
import '../screens/names_screen.dart';
import '../screens/qada_screen.dart';
import '../screens/identify_reciter_screen.dart';
import '../screens/quran_screen.dart';
import '../screens/radio_screen.dart';
import '../screens/tafsir_screen.dart';
import '../screens/ramadan_screen.dart';
import '../screens/reciters_screen.dart';
import '../screens/ruqyah_screen.dart';
import '../screens/sadaqah_screen.dart';
import '../screens/sleep_screen.dart';
import '../screens/tawashih_screen.dart';
import '../screens/tracker_screen.dart';
import '../screens/travel_screen.dart';
import '../screens/zakat_screen.dart';
import '../services/hajj_lessons.dart';
import '../services/lessons.dart';
import '../services/tajweed_lessons.dart';
import '../services/prayer_calc.dart';
import '../bloc/feature_news_cubit.dart';
import '../bloc/pinned_features_cubit.dart';
import '../services/analytics.dart';
import '../theme.dart';
import 'azkar_card.dart';
import 'common.dart';
import 'feature_art.dart';

enum Feature {
  prayer(Icons.schedule_rounded),
  tracker(Icons.insights_rounded),
  quran(Icons.menu_book_rounded, artAsset: 'assets/features/quran_rehal.png'),
  identify(Icons.graphic_eq_rounded),
  khatmah(Icons.flag_rounded),
  hifz(Icons.psychology_rounded),
  tajweed(Icons.record_voice_over_rounded),
  reciters(Icons.headphones_rounded),
  tawashih(Icons.music_note_rounded, highlight: 'tawashih-2026-10'),
  radio(Icons.radio_rounded, highlight: 'radio-2026-10'),
  tafsir(Icons.menu_book_rounded, highlight: 'tafsir-2026-10'),
  qibla(Icons.explore_rounded),
  travel(Icons.flight_takeoff_rounded),
  tasbih(Icons.blur_circular_rounded),
  azkar(Icons.wb_twilight_rounded),
  hisn(Icons.fort_rounded),
  sleep(Icons.bedtime_rounded),
  hadith(Icons.format_quote_rounded),
  books(Icons.auto_stories_rounded, highlight: 'books-2026-10'),
  duas(Icons.volunteer_activism_rounded),
  learn(Icons.school_rounded),
  hajj(Icons.landscape_rounded),
  kids(Icons.child_care_rounded),
  names(Icons.auto_awesome_rounded, artAsset: 'assets/features/asma_allah.jpg'),
  zakat(Icons.savings_rounded),
  sadaqah(Icons.favorite_rounded),
  ruqyah(Icons.shield_moon_rounded),
  fasting(Icons.nightlight_round),
  qada(Icons.event_repeat_rounded),
  ramadan(Icons.mosque_rounded),
  friday(Icons.event_available_rounded),
  calendar(Icons.calendar_month_rounded);

  const Feature(this.icon, {this.artAsset, this.highlight});

  final IconData icon;

  /// Optional flat illustration asset (e.g. mushaf on rehal).
  final String? artAsset;

  /// When set, Explore shows a red "New" badge until dismissed.
  final String? highlight;

  String title(L10n l) => switch (this) {
    prayer => l.featPrayer,
    quran => l.featQuran,
    identify => l.featIdentify,
    reciters => l.featReciters,
    tawashih => l.featTawashih,
    radio => l.featRadio,
    tafsir => l.featTafsir,
    qibla => l.featQibla,
    travel => l.featTravel,
    tasbih => l.featTasbih,
    azkar => l.featAzkar,
    hisn => l.featHisn,
    sleep => l.featSleep,
    hadith => l.featHadith,
    books => l.featBooks,
    duas => l.featDuas,
    learn => l.featLearn,
    hajj => l.featHajj,
    kids => l.featKids,
    names => l.featNames,
    zakat => l.featZakat,
    sadaqah => l.featSadaqah,
    ruqyah => l.featRuqyah,
    fasting => l.featFasting,
    qada => l.featQada,
    khatmah => l.featKhatmah,
    hifz => l.featHifz,
    tajweed => l.featTajweed,
    calendar => l.featCalendar,
    tracker => l.featTracker,
    ramadan => l.featRamadan,
    friday => l.featFriday,
  };

  String subtitle(L10n l) => switch (this) {
    prayer => l.featPrayerSub,
    quran => l.featQuranSub,
    identify => l.featIdentifySub,
    reciters => l.featRecitersSub,
    tawashih => l.featTawashihSub,
    radio => l.featRadioSub,
    tafsir => l.featTafsirSub,
    qibla => l.featQiblaSub,
    travel => l.featTravelSub,
    tasbih => l.featTasbihSub,
    azkar => l.featAzkarSub,
    hisn => l.featHisnSub,
    sleep => l.featSleepSub,
    hadith => l.featHadithSub,
    books => l.featBooksSub,
    duas => l.featDuasSub,
    learn => l.featLearnSub,
    hajj => l.featHajjSub,
    kids => l.featKidsSub,
    names => l.featNamesSub,
    zakat => l.featZakatSub,
    sadaqah => l.featSadaqahSub,
    ruqyah => l.featRuqyahSub,
    fasting => l.featFastingSub,
    qada => l.featQadaSub,
    khatmah => l.featKhatmahSub,
    hifz => l.featHifzSub,
    tajweed => l.featTajweedSub,
    calendar => l.featCalendarSub,
    tracker => l.featTrackerSub,
    ramadan => l.featRamadanSub,
    friday => l.featFridaySub,
  };

  void open(BuildContext context) {
    final l = context.l;
    final tabs = context.read<TabCubit>();
    Route<void>? route;
    switch (this) {
      case prayer:
        tabs.select(AppTab.prayer);
      case qibla:
        tabs.select(AppTab.qibla);
      case tasbih:
        tabs.select(AppTab.tasbih);
      case azkar:
        final day = context.read<PrayerTimesBloc>().state.day;
        final now = context.read<ClockCubit>().state;
        route = AzkarScreen.route(azkarTimeOf(day, now).session);
      case hisn:
        route = HisnScreen.route();
      case sleep:
        route = SleepScreen.route();
      case hadith:
        route = HadithScreen.route();
      case books:
        route = BooksScreen.route();
      case travel:
        route = TravelScreen.route();
      case quran:
        route = QuranScreen.route();
      case identify:
        route = IdentifyReciterScreen.route();
      case reciters:
        route = RecitersScreen.route();
      case tawashih:
        route = TawashihScreen.route();
      case radio:
        route = RadioScreen.route();
      case tafsir:
        route = TafsirScreen.route();
      case duas:
        route = DuasScreen.route();
      case kids:
        route = KidsScreen.route();
      case learn:
        route = LessonsScreen.route(l.featLearn, const [
          wuduLesson,
          salahLesson,
        ], name: name);
      case hajj:
        route = LessonsScreen.route(l.featHajj, const [
          umrahLesson,
          hajjLesson,
        ], name: name);
      case names:
        route = NamesScreen.route();
      case zakat:
        route = ZakatScreen.route();
      case sadaqah:
        route = SadaqahScreen.route();
      case ruqyah:
        route = RuqyahScreen.route();
      case fasting:
        route = FastingScreen.route();
      case qada:
        route = QadaScreen.route();
      case khatmah:
        route = KhatmahScreen.route();
      case hifz:
        route = HifzScreen.route();
      case tajweed:
        route = LessonsScreen.route(l.featTajweed, tajweedLessons, name: name);
      case calendar:
        route = CalendarScreen.route();
      case tracker:
        route = TrackerScreen.route();
      case ramadan:
        route = RamadanScreen.route();
      case friday:
        route = FridayScreen.route();
    }
    if (route != null) Navigator.push(context, route);
  }
}

/// Route name that counts as opening a [Feature], or null.
String? featureFromRoute(String? name) {
  if (name == null || name.isEmpty) return null;
  final feature = name.startsWith('azkar:') ? 'azkar' : name;
  for (final f in Feature.values) {
    if (f.name == feature) return feature;
  }
  return null;
}

/// Sends a Feature Opened event when a named feature route is pushed.
class FeatureRoutes extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    final feature = featureFromRoute(route.settings.name);
    if (feature != null) Analytics.feature(feature);
  }
}

/// Features for today: Ramadan only in Ramadan and Jumu'ah from Maghrib
/// Thursday to Maghrib Friday, each first while it's on.
///
/// Pinned features come right after the seasonal ones, in pin order.
List<Feature> visibleFeatures(BuildContext context) {
  final now = context.watch<ClockCubit>().state;
  final day = context.select((PrayerTimesBloc b) => b.state.day);
  final pinned = context.watch<PinnedFeaturesCubit>().state;
  final friday = isJumuahMood(now, day: day);
  final month = day?.hijriMonth ?? 0;
  final ramadan = (month > 0 ? month : HijriDate.of(DateTime.now()).month) == 9;
  final seasonal = [
    if (ramadan) Feature.ramadan,
    if (friday) Feature.friday,
  ];
  final everyday = [
    Feature.identify,
    for (final f in Feature.values)
      if (f != Feature.identify &&
          f != Feature.ramadan &&
          f != Feature.friday &&
          f != Feature.books &&
          (qiblaEnabled || f != Feature.qibla))
        f,
  ];
  return orderFeatures(seasonal, everyday, pinned);
}

/// [seasonal] first, then pinned features that are available today (in
/// [pinned] order), then the rest of [everyday]. No feature appears twice.
List<Feature> orderFeatures(
  List<Feature> seasonal,
  List<Feature> everyday,
  List<String> pinned,
) {
  final available = {...seasonal, ...everyday};
  final pins = [
    for (final name in pinned)
      for (final f in available)
        if (f.name == name && !seasonal.contains(f)) f,
  ];
  return [
    ...seasonal,
    ...pins,
    for (final f in everyday)
      if (!pins.contains(f)) f,
  ];
}

/// Pins or unpins [feature] and confirms with a short snack bar.
void togglePin(BuildContext context, Feature feature) {
  final l = context.l;
  HapticFeedback.mediumImpact();
  final pinned = context.read<PinnedFeaturesCubit>().toggle(feature.name);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          pinned
              ? l.featurePinned(feature.title(l))
              : l.featureUnpinned(feature.title(l)),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
}

/// Whether [query] matches [feature]'s title or subtitle in Arabic or
/// English, ignoring case, harakat and alef/yaa/taa-marbuta variants.
bool featureMatches(Feature feature, String query) {
  final q = normalizeSearch(query);
  if (q.isEmpty) return true;
  for (final lang in const ['ar', 'en']) {
    final l = lookupL10n(Locale(lang));
    if (normalizeSearch(feature.title(l)).contains(q) ||
        normalizeSearch(feature.subtitle(l)).contains(q)) {
      return true;
    }
  }
  return false;
}

final _harakat = RegExp('[\u064B-\u0652\u0670\u0640]');

/// Lowercase, without tashkeel or tatweel, with common letter variants
/// folded so "اذكار" finds "أذكار".
String normalizeSearch(String text) => text
    .toLowerCase()
    .replaceAll(_harakat, '')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه')
    .trim();

/// 3-column grid of today's features, used on Home.
/// The Explore section on Home: two rows of features, expandable to all.
class FeatureGrid extends StatefulWidget {
  const FeatureGrid({super.key});

  static const columns = 4;
  static const collapsedRows = 2;

  @override
  State<FeatureGrid> createState() => _FeatureGridState();
}

class _FeatureGridState extends State<FeatureGrid> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final all = visibleFeatures(context);
    final noPins = context.select(
      (PinnedFeaturesCubit c) => c.state.isEmpty,
    );
    const collapsed = FeatureGrid.columns * FeatureGrid.collapsedRows;
    final canExpand = all.length > collapsed;
    final shown = _expanded || !canExpand ? all : all.take(collapsed);
    return Column(
      children: [
        SectionHeader(
          l.explore,
          action: canExpand ? (_expanded ? l.showLess : l.seeAll) : null,
          onAction: () => setState(() => _expanded = !_expanded),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: GridView.count(
              crossAxisCount: FeatureGrid.columns,
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: .9,
              children: [for (final f in shown) _FeatureTile(feature: f)],
            ),
          ),
        ),
        if (noPins)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
            child: Text(
              l.pinHint,
              textAlign: TextAlign.center,
              style: Fonts.body(12, color: Palette.inkSoft),
            ),
          ),
      ],
    );
  }
}

class _FeatureTile extends StatelessWidget {
  const _FeatureTile({required this.feature});

  final Feature feature;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final pinned = context.select(
      (PinnedFeaturesCubit c) => c.isPinned(feature.name),
    );
    return Semantics(
      button: true,
      label: feature.title(l),
      hint: pinned ? l.unpinHintA11y : l.pinHintA11y,
      excludeSemantics: true,
      onLongPress: () => togglePin(context, feature),
      child: _tile(context, pinned),
    );
  }

  Widget _tile(BuildContext context, bool pinned) {
    return Material(
      color: Palette.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Palette.rule, width: .7),
      ),
      clipBehavior: Clip.none,
      child: InkWell(
        onTap: () => feature.open(context),
        onLongPress: () => togglePin(context, feature),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  _FeatureGlyph(feature: feature, size: 44),
                  if (pinned)
                    PositionedDirectional(
                      top: -6,
                      end: -8,
                      child: Icon(
                        Icons.push_pin_rounded,
                        size: 14,
                        color: Palette.clay,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Expanded(
                child: Text(
                  feature.title(context.l),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: Fonts.body(
                    11.5,
                    weight: FontWeight.w500,
                  ).copyWith(height: 1.15),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Illustrated icon + optional red "New" pill (whole first day only).
class _FeatureGlyph extends StatelessWidget {
  const _FeatureGlyph({required this.feature, this.size = 44});

  final Feature feature;
  final double size;

  @override
  Widget build(BuildContext context) {
    final news = context.watch<FeatureNewsCubit>();
    final key = feature.highlight;
    final showNew = news.isFresh(key);
    if (key != null && !news.state.containsKey(key)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.read<FeatureNewsCubit>().noteShown(key);
      });
    }
    return SizedBox(
      width: size + 12,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          Positioned(
            bottom: 0,
            child: FeatureArt(feature: feature, size: size),
          ),
          if (showNew)
            Positioned(top: -8, child: _NewBadge(label: context.l.badgeNew))
          else if (feature == Feature.identify || feature == Feature.hifz)
            Positioned(
              top: -8,
              child: _BetaBadge(label: context.l.identifyBeta),
            ),
        ],
      ),
    );
  }
}

class _BetaBadge extends StatelessWidget {
  const _BetaBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFB45309),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: Fonts.body(9.5, color: Colors.white, weight: FontWeight.w700),
      ),
    );
  }
}

class _NewBadge extends StatelessWidget {
  const _NewBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFC62828),
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .18),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Text(
        label,
        style: Fonts.body(9.5, color: Colors.white, weight: FontWeight.w700),
      ),
    );
  }
}

/// Full-width list row, used on the More tab.
class FeatureRow extends StatelessWidget {
  const FeatureRow({super.key, required this.feature});

  final Feature feature;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final pinned = context.select(
      (PinnedFeaturesCubit c) => c.isPinned(feature.name),
    );
    return ListTile(
      onTap: () => feature.open(context),
      onLongPress: () => togglePin(context, feature),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
      leading: _FeatureGlyph(feature: feature, size: 42),
      title: Text(
        feature.title(l),
        style: Fonts.body(16, weight: FontWeight.w500),
      ),
      subtitle: Text(
        feature.subtitle(l),
        style: Fonts.body(13, color: Palette.inkSoft),
      ),
      trailing: IconButton(
        tooltip: pinned ? l.unpinFeature : l.pinFeature,
        onPressed: () => togglePin(context, feature),
        icon: Icon(
          pinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
          color: pinned ? Palette.clay : Palette.rule,
          size: 20,
        ),
      ),
    );
  }
}
