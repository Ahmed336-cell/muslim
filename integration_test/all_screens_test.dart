// Every screen, English then Arabic.
//
//   flutter drive --driver=test_driver/all_screenshots.dart \
//     --target=integration_test/all_screens_test.dart -d <device>
//
// PNGs land in screenshots/app/{en,ar}/.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:integration_test/integration_test.dart';
import 'package:muslim/bloc/duas/dua_library_bloc.dart';
import 'package:muslim/bloc/onboarding_cubit.dart';
import 'package:muslim/bloc/settings_cubit.dart';
import 'package:muslim/bloc/tab_cubit.dart';
import 'package:muslim/l10n/l10n.dart';
import 'package:muslim/main.dart';
import 'package:muslim/screens/azkar_screen.dart';
import 'package:muslim/screens/book_reader_screen.dart';
import 'package:muslim/screens/books_screen.dart';
import 'package:muslim/screens/calendar_screen.dart';
import 'package:muslim/screens/credits_screen.dart';
import 'package:muslim/screens/dua_screen.dart';
import 'package:muslim/screens/duas_screen.dart';
import 'package:muslim/screens/fasting_screen.dart';
import 'package:muslim/screens/friday_screen.dart';
import 'package:muslim/screens/hadith_screen.dart';
import 'package:muslim/screens/hifz_screen.dart';
import 'package:muslim/screens/hisn_screen.dart';
import 'package:muslim/screens/home_screen.dart';
import 'package:muslim/screens/identify_reciter_screen.dart';
import 'package:muslim/screens/iqama_screen.dart';
import 'package:muslim/screens/khatmah_screen.dart';
import 'package:muslim/screens/kids_screen.dart';
import 'package:muslim/screens/lesson_screen.dart';
import 'package:muslim/screens/mushaf_screen.dart';
import 'package:muslim/screens/names_screen.dart';
import 'package:muslim/screens/onboarding_screen.dart';
import 'package:muslim/screens/qada_screen.dart';
import 'package:muslim/screens/qibla_ar_screen.dart';
import 'package:muslim/screens/quran_screen.dart';
import 'package:muslim/screens/radio_screen.dart';
import 'package:muslim/screens/ramadan_screen.dart';
import 'package:muslim/screens/recite_history_screen.dart';
import 'package:muslim/screens/reciters_screen.dart';
import 'package:muslim/screens/ruqyah_screen.dart';
import 'package:muslim/screens/sadaqah_screen.dart';
import 'package:muslim/screens/sleep_screen.dart';
import 'package:muslim/screens/tafsir_screen.dart';
import 'package:muslim/screens/tawashih_screen.dart';
import 'package:muslim/screens/tracker_screen.dart';
import 'package:muslim/screens/travel_screen.dart';
import 'package:muslim/screens/zakat_screen.dart';
import 'package:muslim/services/books.dart';
import 'package:muslim/services/hajj_lessons.dart';
import 'package:muslim/services/hisn.dart';
import 'package:muslim/services/kids_content.dart';
import 'package:muslim/services/lessons.dart';
import 'package:muslim/services/tajweed_lessons.dart';
import 'package:path_provider/path_provider.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> wait(WidgetTester tester, [int seconds = 3]) async {
    for (var i = 0; i < seconds * 10; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
    }
  }

  testWidgets('all screens en and ar', (tester) async {
    HydratedBloc.storage = await HydratedStorage.build(
      storageDirectory: HydratedStorageDirectory(
        (await getApplicationSupportDirectory()).path,
      ),
    );
    await HydratedBloc.storage.clear();

    var key = const String.fromEnvironment('ISLAMIC_API_KEY');
    if (key.isEmpty) {
      try {
        final env = jsonDecode(
          await rootBundle.loadString('assets/env/env.json'),
        );
        key = (env as Map<String, dynamic>)['ISLAMIC_API_KEY'] as String? ?? '';
      } catch (_) {}
    }
    await tester.pumpWidget(MuslimApp(apiKey: key));
    await wait(tester, 2);

    BuildContext ctx() => tester.element(find.byType(Navigator).first);
    NavigatorState nav() =>
        tester.state<NavigatorState>(find.byType(Navigator).first);

    Future<void> until(Finder finder, [int seconds = 20]) async {
      for (var i = 0; i < seconds * 10; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump();
        if (finder.evaluate().isNotEmpty) return;
      }
    }

    Future<void> dismissDialog() async {
      final dialog = find.byType(AlertDialog);
      if (dialog.evaluate().isEmpty) return;
      final stop = find.descendant(
        of: dialog,
        matching: find.byType(TextButton),
      );
      if (stop.evaluate().isEmpty) return;
      await tester.tap(stop.first);
      await wait(tester, 1);
    }

    Future<void> scrollBy(double dy) async {
      final size = tester.view.physicalSize / tester.view.devicePixelRatio;
      final start = Offset(size.width / 2, size.height * 0.62);
      final gesture = await tester.startGesture(start);
      await gesture.moveBy(Offset(0, dy));
      await tester.pump();
      await gesture.up();
      await wait(tester, 1);
    }

    ctx().read<SettingsCubit>()
      ..setTheme(AppTheme.light)
      ..setCity('makkah')
      ..setLanguage('en');
    await wait(tester, 1);

    var lang = 'en';
    Future<void> shot(String name) async {
      await dismissDialog();
      await binding.takeScreenshot('$lang/$name');
    }

    Future<void> useLang(String language) async {
      lang = language;
      ctx().read<SettingsCubit>().setLanguage(language);
      await wait(tester, 2);
    }

    for (final language in ['en', 'ar']) {
      await useLang(language);
      await until(find.byType(OnboardingScreen));
      ctx().read<OnboardingCubit>().goTo(0);
      await wait(tester, 1);
      const steps = [
        '01_onboarding_welcome',
        '02_onboarding_location',
        '03_onboarding_reminders',
        '04_onboarding_mushaf',
        '05_onboarding_done',
      ];
      for (final (i, name) in steps.indexed) {
        ctx().read<OnboardingCubit>().goTo(i);
        await wait(tester, 2);
        await shot(name);
      }
    }

    ctx().read<OnboardingCubit>().complete();
    await until(find.byType(HomeScreen));
    await wait(tester, 8);
    await dismissDialog();

    Future<void> visit(String name, Route<void> route, [int seconds = 4]) async {
      nav().push(route);
      await wait(tester, seconds);
      await shot(name);
      nav().pop();
      await wait(tester, 1);
    }

    Future<void> tab(AppTab tab) async {
      ctx().read<TabCubit>().select(tab);
      await wait(tester, 3);
    }

    for (final language in ['en', 'ar']) {
      await useLang(language);
      await until(find.byType(HomeScreen));
      ctx().read<TabCubit>().select(AppTab.home);
      nav().popUntil((r) => r.isFirst);
      await wait(tester, 4);
      await dismissDialog();

      await shot('06_home');
      await scrollBy(-520);
      await shot('07_home_below');
      await scrollBy(520);

      await tab(AppTab.prayer);
      await shot('08_prayer');
      await tab(AppTab.qibla);
      await shot('09_qibla');
      await tab(AppTab.tasbih);
      await shot('10_tasbih');
      await tab(AppTab.more);
      await shot('11_more');
      await scrollBy(-700);
      await shot('12_more_mid');
      await scrollBy(-700);
      await shot('13_more_bottom');
      await tab(AppTab.home);

      final l = ctx().l;
      await visit('14_quran', QuranScreen.route());
      await visit('15_mushaf', MushafScreen.route(1), 6);
      await visit('16_identify', IdentifyReciterScreen.route());
      await visit('17_reciters', RecitersScreen.route(), 6);
      await visit('18_tawashih', TawashihScreen.route(), 6);
      await visit('19_radio', RadioScreen.route());
      await visit('20_tafsir', TafsirScreen.route(), 6);
      await visit('21_travel', TravelScreen.route());
      await visit('22_hisn', HisnScreen.route());
      await visit('23_sleep', SleepScreen.route());
      await visit('24_azkar_morning', AzkarScreen.route(AzkarSession.morning));
      await visit('25_azkar_evening', AzkarScreen.route(AzkarSession.evening));
      await visit('26_hadith', HadithScreen.route());
      await visit('27_books', BooksScreen.route());
      await visit('28_book', BookReaderScreen.route(islamicBooks.first), 5);
      await visit('29_duas', DuasScreen.route(), 6);
      final dua = ctx()
          .read<DuaLibraryBloc>()
          .state
          .library
          ?.duas
          .values
          .firstOrNull;
      if (dua != null) await visit('30_dua', DuaScreen.route(dua));
      await visit('31_kids', KidsScreen.route());
      await visit('32_kids_letters', LessonScreen.route(lettersLesson()));
      await visit('33_kids_duas', LessonScreen.route(kidsDuas));
      await visit(
        '34_learn',
        LessonsScreen.route(l.featLearn, const [wuduLesson, salahLesson]),
      );
      await visit('35_wudu', LessonScreen.route(wuduLesson));
      await visit('36_salah', LessonScreen.route(salahLesson));
      await visit(
        '37_hajj',
        LessonsScreen.route(l.featHajj, const [umrahLesson, hajjLesson]),
      );
      await visit('38_umrah', LessonScreen.route(umrahLesson));
      await visit('39_hajj_steps', LessonScreen.route(hajjLesson));
      await visit('40_names', NamesScreen.route(), 6);
      await visit('41_zakat', ZakatScreen.route(), 5);
      await visit('42_sadaqah', SadaqahScreen.route());
      await visit('43_ruqyah', RuqyahScreen.route(), 5);
      await visit('44_fasting', FastingScreen.route(), 5);
      await visit('45_qada', QadaScreen.route());
      await visit('46_khatmah', KhatmahScreen.route());
      await visit('47_hifz', HifzScreen.route());
      await visit('48_hifz_history', ReciteHistoryScreen.route());
      await visit(
        '49_tajweed',
        LessonsScreen.route(l.featTajweed, tajweedLessons),
      );
      await visit('50_tajweed_lesson', LessonScreen.route(tajweedLessons.first));
      await visit('51_calendar', CalendarScreen.route());
      await visit('52_tracker', TrackerScreen.route());
      await visit('53_ramadan', RamadanScreen.route());
      await visit('54_friday', FridayScreen.route());
      await visit('55_iqama', IqamaScreen.route());
      await visit('56_credits', CreditsScreen.route());
      await visit('57_privacy', PrivacyScreen.route());
      await visit('58_qibla_ar', QiblaArScreen.route(), 3);
    }
  }, timeout: const Timeout(Duration(minutes: 30)));
}
