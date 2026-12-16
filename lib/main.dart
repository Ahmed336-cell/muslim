import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import 'app_blocs.dart';
import 'bloc/onboarding_cubit.dart';
import 'bloc/settings_cubit.dart';
import 'bloc/tab_cubit.dart';
import 'l10n/l10n.dart';
import 'screens/azkar_screen.dart';
import 'screens/dhikr_screen.dart';
import 'screens/friday_screen.dart';
import 'screens/home_screen.dart';
import 'screens/khatmah_screen.dart';
import 'screens/more_screen.dart';
import 'screens/mushaf_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/prayer_screen.dart';
import 'screens/qibla_screen.dart';
import 'screens/sadaqah_screen.dart';
import 'screens/sleep_screen.dart';
import 'services/analytics.dart';
import 'services/ambient.dart';
import 'services/hadith.dart';
import 'services/hisn.dart';
import 'services/home_widgets.dart';
import 'services/islamic_api.dart';
import 'services/live_activity.dart';
import 'services/location.dart';
import 'services/notifications.dart';
import 'services/offline_cache.dart';
import 'services/mushaf_fonts.dart';
import 'services/player.dart';
import 'services/prayer_silence.dart';
import 'services/printed_mushaf.dart';
import 'services/quran.dart';
import 'services/quran_text.dart';
import 'services/recitation.dart';
import 'services/recite_engine.dart';
import 'services/reciter_id.dart';
import 'theme.dart';
import 'widgets/app_restart.dart';
import 'widgets/features.dart';
import 'widgets/home_widget_sync.dart';
import 'widgets/location_prompt.dart';
import 'widgets/recite_keep_alive.dart';
import 'widgets/live_activity_sync.dart';
import 'widgets/mini_player.dart';
import 'widgets/store_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final env = await _loadEnv();
  if (env.sentryDsn.isEmpty) {
    await _start(env);
    return;
  }
  await SentryFlutter.init((options) {
    options.dsn = env.sentryDsn;
    options.environment = kReleaseMode ? 'production' : 'development';
    options.sendDefaultPii = false;
    options.tracesSampleRate = 0;
  }, appRunner: () => _start(env));
}

Future<void> _start(_Env env) async {
  if (Sentry.isEnabled) Bloc.observer = _SentryBlocObserver();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  HydratedBloc.storage = await HydratedStorage.build(
    storageDirectory: kIsWeb
        ? HydratedStorageDirectory.web
        : HydratedStorageDirectory(
            (await getApplicationSupportDirectory()).path,
          ),
  );
  try {
    await JustAudioBackground.init(
      androidNotificationChannelId: 'com.elmoahm.sabeelk.recitation',
      androidNotificationChannelName: 'Quran recitation',
      androidNotificationOngoing: true,
      androidNotificationIcon: 'drawable/ic_stat_sabeelak',
      notificationColor: const Color(0xFF1E4D3A),
    );
  } catch (_) {
    // Playback still works in the foreground.
  }
  await usePlaybackSession();
  await Analytics.init(env.mixpanelToken);
  runApp(MuslimApp(apiKey: env.apiKey));
}

class _Env {
  const _Env({
    required this.apiKey,
    required this.sentryDsn,
    required this.mixpanelToken,
  });

  final String apiKey;
  final String sentryDsn;
  final String mixpanelToken;
}

/// `--dart-define` wins; otherwise the bundled assets/env/env.json.
Future<_Env> _loadEnv() async {
  const definedKey = String.fromEnvironment('ISLAMIC_API_KEY');
  const definedDsn = String.fromEnvironment('SENTRY_DSN');
  const definedMixpanel = String.fromEnvironment('MIXPANEL_TOKEN');
  var apiKey = definedKey;
  var sentryDsn = definedDsn;
  var mixpanelToken = definedMixpanel;
  if (apiKey.isEmpty || sentryDsn.isEmpty || mixpanelToken.isEmpty) {
    try {
      final json = jsonDecode(
        await rootBundle.loadString('assets/env/env.json'),
      );
      final map = json as Map<String, dynamic>;
      if (apiKey.isEmpty) {
        apiKey = map['ISLAMIC_API_KEY'] as String? ?? '';
      }
      if (sentryDsn.isEmpty) sentryDsn = map['SENTRY_DSN'] as String? ?? '';
      if (mixpanelToken.isEmpty) {
        mixpanelToken = map['MIXPANEL_TOKEN'] as String? ?? '';
      }
    } catch (_) {}
  }
  return _Env(
    apiKey: apiKey,
    sentryDsn: sentryDsn,
    mixpanelToken: mixpanelToken,
  );
}

class _SentryBlocObserver extends BlocObserver {
  @override
  void onError(BlocBase<dynamic> bloc, Object error, StackTrace stackTrace) {
    Sentry.captureException(error, stackTrace: stackTrace);
    super.onError(bloc, error, stackTrace);
  }
}

class MuslimApp extends StatelessWidget {
  const MuslimApp({
    super.key,
    this.api,
    this.quranApi,
    this.location,
    this.notifier,
    this.audio,
    this.ambient,
    this.recitersApi,
    this.audioStore,
    this.hisn,
    this.homeWidgets,
    this.reciteEngine,
    this.reciterId,
    this.apiKey,
  });

  /// Injected in tests.
  final IslamicApi? api;
  final QuranApi? quranApi;
  final LocationService? location;
  final PrayerNotifier? notifier;
  final AudioEngine? audio;
  final AmbientEngine? ambient;
  final RecitersApi? recitersApi;
  final AudioStore? audioStore;
  final HisnRepository? hisn;
  final HomeWidgets? homeWidgets;
  final ReciteEngine? reciteEngine;
  final ReciterId? reciterId;
  final String? apiKey;

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        // Text from every API is kept on disk for offline use.
        RepositoryProvider(create: (_) => OfflineClient()),
        RepositoryProvider(
          create: (c) =>
              api ??
              IslamicApi(client: c.read<OfflineClient>(), apiKey: apiKey),
        ),
        RepositoryProvider(create: (_) => QuranText()),
        RepositoryProvider(
          create: (c) =>
              quranApi ??
              QuranApi(
                client: c.read<OfflineClient>(),
                text: c.read<QuranText>(),
              ),
        ),
        RepositoryProvider(create: (_) => homeWidgets ?? HomeWidgets()),
        RepositoryProvider(create: (_) => const LiveActivity()),
        RepositoryProvider(create: (_) => location ?? const LocationService()),
        RepositoryProvider(create: (_) => notifier ?? PrayerNotifier()),
        RepositoryProvider(create: (_) => const PrayerSilence()),
        RepositoryProvider(create: (_) => MushafLayouts()),
        RepositoryProvider(create: (_) => MushafFonts()),
        RepositoryProvider(
          create: (c) =>
              recitersApi ?? RecitersApi(client: c.read<OfflineClient>()),
        ),
        RepositoryProvider(create: (_) => audioStore ?? AudioStore()),
        RepositoryProvider(create: (_) => hisn ?? HisnRepository()),
        RepositoryProvider(create: (_) => HadithRepository()),
        RepositoryProvider(create: (_) => reciteEngine ?? ReciteEngine()),
        RepositoryProvider(create: (_) => reciterId ?? ReciterId()),
        RepositoryProvider<AudioEngine>(
          create: (_) => audio ?? JustAudioEngine(),
        ),
        RepositoryProvider<AmbientEngine>(
          create: (_) => ambient ?? AudioplayersAmbient(),
        ),
      ],
      // Restoring a backup restarts everything below, so each hydrated
      // cubit reads its restored state.
      child: AppRestartScope(
        child: BlocProvider(
          create: (_) => SettingsCubit(
            initialLanguage: PlatformDispatcher.instance.locale.languageCode,
          ),
          child: const AppBlocs(child: _App()),
        ),
      ),
    );
  }
}

class _App extends StatefulWidget {
  const _App();

  @override
  State<_App> createState() => _AppState();
}

/// Marks every element below [element] dirty, so widgets that read the
/// static [Palette] restyle without losing their state.
void _rebuildAll(Element element) {
  element.markNeedsBuild();
  element.visitChildren(_rebuildAll);
}

class _AppState extends State<_App> {
  bool? _wasDark;

  @override
  Widget build(BuildContext context) {
    final lang = context.select((SettingsCubit c) => c.state.language);
    final theme = context.select((SettingsCubit c) => c.state.theme);
    final dark = switch (theme) {
      AppTheme.dark => true,
      AppTheme.light => false,
      AppTheme.system =>
        MediaQuery.platformBrightnessOf(context) == Brightness.dark,
    };
    Fonts.arabicUi = lang == 'ar';
    Palette.dark = dark;
    // A theme change (often the system going dark at sunset) restyles in
    // place, so an open page — the mushaf, a recitation — stays open.
    if (_wasDark != null && _wasDark != dark) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) (context as Element).visitChildren(_rebuildAll);
      });
    }
    _wasDark = dark;

    return MaterialApp(
      // New key per language so every screen reloads its text; the tab
      // survives because it lives in TabCubit above.
      key: ValueKey(lang),
      onGenerateTitle: (context) => context.l.appName,
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: appMessengerKey,
      theme: buildTheme(),
      locale: Locale(lang),
      builder: (context, child) =>
          ReciteKeepAlive(child: child ?? const SizedBox.shrink()),
      navigatorObservers: [
        FeatureRoutes(),
        if (Sentry.isEnabled) SentryNavigatorObserver(),
      ],
      supportedLocales: L10n.supportedLocales,
      localizationsDelegates: const [
        L10n.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: StoreGate(
        child: context.select((OnboardingCubit c) => c.state.done)
            ? const ReviewPrompt(
                child: _NotificationTaps(
                  child: HomeWidgetSync(
                    child: LiveActivitySync(
                      child: LocationPrompt(child: Shell()),
                    ),
                  ),
                ),
              )
            : const OnboardingScreen(),
      ),
    );
  }
}

/// Opens the screen a tapped notification points at.
class _NotificationTaps extends StatefulWidget {
  const _NotificationTaps({required this.child});

  final Widget child;

  @override
  State<_NotificationTaps> createState() => _NotificationTapsState();
}

class _NotificationTapsState extends State<_NotificationTaps> {
  StreamSubscription<String>? _taps;

  @override
  void initState() {
    super.initState();
    final notifier = context.read<PrayerNotifier>();
    _taps = notifier.taps.listen(_open);
    notifier.launchPayload().then((p) {
      if (p != null) _open(p);
    }, onError: (Object _) {});
  }

  void _open(String payload) {
    if (!mounted) return;
    if (payload == 'prayer') {
      Navigator.of(context).popUntil((r) => r.isFirst);
      context.read<TabCubit>().select(AppTab.prayer);
      return;
    }
    if (payload == 'sleep') {
      Navigator.of(context)
        ..popUntil((r) => r.isFirst)
        ..push(SleepScreen.route());
      return;
    }
    final Route<void>? quran = switch (payload.split(':')) {
      ['kahf'] => MushafScreen.route(18),
      ['friday'] => FridayScreen.route(),
      ['khatmah'] => KhatmahScreen.route(),
      ['sadaqah'] => SadaqahScreen.route(),
      ['ayah', final s, final a] => MushafScreen.route(
        int.tryParse(s) ?? 1,
        ayah: int.tryParse(a) ?? 1,
        highlight: true,
      ),
      _ => null,
    };
    if (quran != null) {
      Navigator.of(context)
        ..popUntil((r) => r.isFirst)
        ..push(quran);
      return;
    }
    final session = AzkarSession.values
        .where((s) => payload == 'azkar:${s.name}')
        .firstOrNull;
    if (session == null) return;
    final nav = Navigator.of(context);
    nav.popUntil((r) => r.isFirst);
    nav.push(AzkarScreen.route(session));
  }

  @override
  void dispose() {
    _taps?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class Shell extends StatelessWidget {
  const Shell({super.key});

  static Widget _page(AppTab tab) => switch (tab) {
    AppTab.home => const HomeScreen(),
    AppTab.prayer => const PrayerScreen(),
    AppTab.qibla => const QiblaScreen(),
    AppTab.tasbih => const DhikrScreen(),
    AppTab.more => const MoreScreen(),
  };

  static NavigationDestination _destination(AppTab tab, L10n l) =>
      switch (tab) {
        AppTab.home => NavigationDestination(
          icon: const Icon(Icons.home_outlined),
          selectedIcon: const Icon(Icons.home_rounded),
          label: l.navHome,
        ),
        AppTab.prayer => NavigationDestination(
          icon: const Icon(Icons.schedule_outlined),
          selectedIcon: const Icon(Icons.schedule_rounded),
          label: l.navPrayer,
        ),
        AppTab.qibla => NavigationDestination(
          icon: const Icon(Icons.explore_outlined),
          selectedIcon: const Icon(Icons.explore_rounded),
          label: l.navQibla,
        ),
        AppTab.tasbih => NavigationDestination(
          icon: const Icon(Icons.blur_circular_outlined),
          selectedIcon: const Icon(Icons.blur_circular_rounded),
          label: l.navTasbih,
        ),
        AppTab.more => NavigationDestination(
          icon: const Icon(Icons.grid_view_outlined),
          selectedIcon: const Icon(Icons.grid_view_rounded),
          label: l.navMore,
        ),
      };

  @override
  Widget build(BuildContext context) {
    final tab = context.watch<TabCubit>().state;
    final l = context.l;
    final tabs = AppTab.visible;
    final index = tabs.contains(tab) ? tabs.indexOf(tab) : 0;

    return PopScope(
      canPop: tab == AppTab.home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.read<TabCubit>().select(AppTab.home);
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: tab == AppTab.home || Palette.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        child: Scaffold(
          body: IndexedStack(
            index: index,
            children: [for (final t in tabs) _page(t)],
          ),
          bottomNavigationBar: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const MiniPlayer(safeArea: false),
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: Palette.rule, width: .7),
                  ),
                ),
                child: NavigationBar(
                  selectedIndex: index,
                  onDestinationSelected: (i) =>
                      context.read<TabCubit>().select(tabs[i]),
                  destinations: [for (final t in tabs) _destination(t, l)],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
