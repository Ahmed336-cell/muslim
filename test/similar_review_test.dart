import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:muslim/bloc/onboarding_cubit.dart';
import 'package:muslim/bloc/quran/hifz_cubit.dart';
import 'package:muslim/main.dart';
import 'package:muslim/screens/similar_review_screen.dart';
import 'package:muslim/services/islamic_api.dart';
import 'package:muslim/widgets/mutashabihat.dart';

import 'fake_audio.dart';
import 'helpers.dart';

class _OfflineApi extends IslamicApi {
  _OfflineApi() : super(apiKey: 'test');
}

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in [
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers.global/events',
      'xyz.luan/audioplayers',
      'home_widget/updates',
    ]) {
      messenger.setMockMethodCallHandler(MethodChannel(channel), (_) async {
        return null;
      });
    }
  });

  testWidgets('reviews the Hifz surah one ayah at a time', (tester) async {
    final onError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exception is! MissingPluginException) {
        onError?.call(details);
      }
    };
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    useMemoryStorage();
    OnboardingCubit().complete();
    await tester.pumpWidget(
      MuslimApp(
        api: _OfflineApi(),
        audio: FakeEngine(),
        ambient: FakeAmbient(),
        audioStore: FakeStore(),
      ),
    );
    await tester.pump();
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.context.read<HifzCubit>().setSurah(2);
    nav.push(SimilarReviewScreen.route());

    Future<void> settle() async {
      for (var i = 0; i < 40; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 50));
        if (find.textContaining('1 / ').evaluate().isNotEmpty ||
            find.textContaining('١ / ').evaluate().isNotEmpty) {
          return;
        }
      }
    }

    await settle();
    final list = find
        .descendant(
          of: find.byType(SimilarReviewScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    expect(
      find.byWidgetPredicate(
        (w) => w is Text && RegExp(r'^[1١] / ').hasMatch(w.data ?? ''),
      ),
      findsOneWidget,
    );
    expect(find.byType(SimilarAyahs), findsNothing);

    final reveal = find.byIcon(Icons.visibility_outlined);
    await tester.scrollUntilVisible(reveal, 200, scrollable: list);
    await tester.tap(reveal);
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    await tester.scrollUntilVisible(
      find.byType(SimilarAyahs),
      200,
      scrollable: list,
    );
    expect(find.byType(SimilarAyahs), findsOneWidget);

    final next = find.byIcon(Icons.navigate_next_rounded);
    await tester.scrollUntilVisible(next, -200, scrollable: list);
    await tester.tap(next);
    await tester.pump();
    expect(find.byType(SimilarAyahs), findsNothing);
    expect(
      find.byWidgetPredicate(
        (w) => w is Text && RegExp(r'^[2٢] / ').hasMatch(w.data ?? ''),
      ),
      findsOneWidget,
    );

    // Star the first similar ayah, then review only starred pairs.
    await tester.scrollUntilVisible(reveal, 200, scrollable: list);
    await tester.tap(reveal);
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    final star = find.byIcon(Icons.star_border_rounded);
    await tester.dragUntilVisible(
      star.hitTestable().first,
      list,
      const Offset(0, -200),
    );
    await tester.tap(star.first);
    await tester.pump();
    expect(nav.context.read<HifzCubit>().state.tricky, hasLength(1));

    final chip = find.byType(FilterChip);
    await tester.drag(list, const Offset(0, 5000));
    await tester.pump();
    await tester.tap(chip);
    await tester.pump();
    expect(
      find.byWidgetPredicate(
        (w) => w is Text && RegExp(r'^[1١] / [2٢]$').hasMatch(w.data ?? ''),
      ),
      findsOneWidget,
    );
  });
}
