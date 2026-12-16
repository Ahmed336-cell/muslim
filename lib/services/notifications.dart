import 'dart:async';
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'adhan.dart';
import 'hisn.dart';
import 'islamic_api.dart';

/// White silhouette; Android tints it and rejects full-colour icons.
const _icon = 'ic_stat_sabeelak';
const _brand = Color(0xFF1E4D3A);

class PrayerReminder {
  const PrayerReminder({
    required this.id,
    required this.prayer,
    required this.at,
  });

  final int id;

  /// API key, e.g. 'Fajr'.
  final String prayer;

  /// UTC instant of the adhan.
  final DateTime at;
}

const reminderPrayers = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];

/// Remaining reminders for [prayers] today and on the following days the
/// [day] knows. Times are wall-clock in the city, so they're converted with
/// the city's UTC offset when known.
List<PrayerReminder> remindersFor(
  PrayerDay day,
  Set<String> prayers,
  DateTime now,
) {
  final cityNow = day.cityNow(now);
  return [
    for (final (d, times) in [day.prayers, ...day.following].indexed)
      for (final (i, p) in times.indexed)
        if (prayers.contains(p.name))
          if (cityInstant(day, cityNow, d, p.hour, p.minute) case final at
              when at.isAfter(now.toUtc()))
            PrayerReminder(id: d * 6 + i + 1, prayer: p.name, at: at),
  ];
}

/// UTC instant of [hour]:[minute] in the city, [days] after [cityNow].
DateTime cityInstant(
  PrayerDay day,
  DateTime cityNow,
  int days,
  int hour,
  int minute,
) {
  final offset = day.utcOffset;
  if (offset == null) {
    return DateTime(
      cityNow.year,
      cityNow.month,
      cityNow.day + days,
      hour,
      minute,
    ).toUtc();
  }
  return DateTime.utc(
    cityNow.year,
    cityNow.month,
    cityNow.day + days,
    hour,
    minute,
  ).subtract(offset);
}

class AzkarReminder {
  const AzkarReminder({
    required this.id,
    required this.session,
    required this.at,
  });

  final int id;
  final AzkarSession session;

  /// UTC instant.
  final DateTime at;

  String get payload => 'azkar:${session.name}';
}

/// One reminder per enabled session for each of the next [days] days, at
/// device-local [times] (minutes after midnight). Rescheduled on every app
/// start, so the window keeps rolling forward.
List<AzkarReminder> azkarRemindersFor(
  Map<AzkarSession, int> times,
  DateTime now, {
  int days = 7,
}) {
  final local = now.toLocal();
  return [
    for (var d = 0; d <= days; d++)
      for (final MapEntry(key: session, value: minutes) in times.entries)
        if (DateTime(
              local.year,
              local.month,
              local.day + d,
              minutes ~/ 60,
              minutes % 60,
            )
            case final at when at.isAfter(local))
          AzkarReminder(
            id: azkarIdBase + d * 2 + session.index,
            session: session,
            at: at.toUtc(),
          ),
  ];
}

/// Prayer reminders use ids below this; adhkar reminders from it upwards.
const azkarIdBase = 100;

/// Daily ayah, Friday and suhoor reminders use ids from here up.
const extraIdBase = 200;

/// A one-off notification with its text already in the app language.
class ExtraReminder {
  const ExtraReminder({
    required this.id,
    required this.at,
    required this.title,
    required this.body,
    this.payload,
  });

  final int id;

  /// UTC instant.
  final DateTime at;
  final String title;
  final String body;
  final String? payload;
}

/// Local notifications at prayer times; replaced by a fake in tests.
class PrayerNotifier {
  PrayerNotifier();

  final _plugin = FlutterLocalNotificationsPlugin();
  final _taps = StreamController<String>.broadcast();
  Future<void>? _ready;
  bool _launchRead = false;

  /// iOS keeps at most this many pending local notifications.
  static const iosPendingLimit = 64;

  /// Fire time of every reminder scheduled in this run, by id, so the
  /// soonest ones can be kept within [iosPendingLimit].
  final _pendingAt = <int, DateTime>{};

  /// Payloads of notifications tapped while the app is running.
  Stream<String> get taps => _taps.stream;

  Future<void> _init() => _ready ??= () async {
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(_icon),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) {
        if (r.payload case final p? when p.isNotEmpty) _taps.add(p);
      },
    );
  }();

  /// Payload of the notification that launched the app; null after the
  /// first call so the app opens it only once.
  Future<String?> launchPayload() async {
    if (_launchRead) return null;
    _launchRead = true;
    await _init();
    final details = await _plugin.getNotificationAppLaunchDetails();
    return details?.didNotificationLaunchApp ?? false
        ? details?.notificationResponse?.payload
        : null;
  }

  Future<bool> requestPermission() async {
    await _init();
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return await _plugin
              .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin
              >()
              ?.requestPermissions(alert: true, sound: true) ??
          false;
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return await _plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.requestNotificationsPermission() ??
          false;
    }
    return false;
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      defaultTargetPlatform == TargetPlatform.android
      ? _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
      : null;

  /// Whether Android lets the adhan fire at the exact minute. Since Android
  /// 14 this is off by default for new installs, and without it Doze can
  /// hold a prayer notification back by several minutes. Always true on
  /// other platforms.
  Future<bool> canScheduleExact() async {
    try {
      await _init();
      return await _android?.canScheduleExactNotifications() ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Opens the system "Alarms & reminders" switch for the app; true once
  /// the user allows it.
  Future<bool> requestExactAlarms() async {
    try {
      await _init();
      return await _android?.requestExactAlarmsPermission() ?? true;
    } catch (_) {
      return false;
    }
  }

  /// Replaces every pending reminder with [reminders]; [voice] null uses
  /// the system notification sound. Uses exact alarms when allowed, so the
  /// adhan is on time even while the phone is idle.
  Future<void> schedule(
    List<PrayerReminder> reminders, {
    required String Function(String prayer) title,
    required String body,
    AdhanVoice? voice,
  }) async {
    await _init();
    await _cancelWhere((id) => id < azkarIdBase);
    if (voice != null) await installIosSound(voice);
    final details = NotificationDetails(
      android: voice == null
          ? const AndroidNotificationDetails(
              'prayer_times',
              'Prayer times',
              channelDescription: 'A reminder when each prayer time begins',
              icon: _icon,
              color: _brand,
              importance: Importance.high,
              priority: Priority.high,
            )
          : AndroidNotificationDetails(
              voice.channel,
              'Adhan · ${voice.english}',
              channelDescription: 'The adhan when each prayer time begins',
              icon: _icon,
              color: _brand,
              importance: Importance.max,
              priority: Priority.max,
              sound: RawResourceAndroidNotificationSound(voice.sound),
              category: AndroidNotificationCategory.alarm,
            ),
      iOS: DarwinNotificationDetails(
        presentSound: true,
        sound: voice == null ? null : '${voice.sound}.caf',
      ),
    );
    final mode = await canScheduleExact()
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
    for (final r in reminders) {
      _pendingAt[r.id] = r.at;
      await _plugin.zonedSchedule(
        id: r.id,
        scheduledDate: tz.TZDateTime.from(r.at, tz.UTC),
        title: title(r.prayer),
        body: body,
        notificationDetails: details,
        androidScheduleMode: mode,
      );
    }
    await _trimForIos();
  }

  static const workId = 9001;

  /// Ongoing notice while the recitation model downloads or a check runs.
  /// Safe to call again as progress changes.
  Future<void> showWork(String title, String body, {double? progress}) async {
    try {
      await _init();
      final percent = progress == null
          ? null
          : (progress * 100).round().clamp(0, 100);
      await _plugin.show(
        id: workId,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'recite_work',
            'Recitation tools',
            channelDescription: 'Model download and recitation check',
            icon: _icon,
            color: _brand,
            importance: Importance.low,
            priority: Priority.low,
            ongoing: true,
            onlyAlertOnce: true,
            showProgress: percent != null,
            maxProgress: 100,
            progress: percent ?? 0,
            playSound: false,
            enableVibration: false,
          ),
          iOS: const DarwinNotificationDetails(
            presentSound: false,
            presentBanner: false,
            presentList: true,
          ),
        ),
      );
    } catch (_) {}
  }

  Future<void> clearWork() async {
    try {
      await _init();
      await _plugin.cancel(id: workId);
    } catch (_) {}
  }

  static const identifyReadyId = 9002;

  /// One-shot notice when background identify finishes.
  Future<void> showIdentifyReady({
    required String title,
    required String body,
  }) async {
    try {
      await _init();
      await _plugin.show(
        id: identifyReadyId,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'identify_ready',
            'Identify reciter',
            channelDescription: 'When a background identify finishes',
            icon: _icon,
            color: _brand,
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(presentSound: true),
        ),
        payload: 'identify',
      );
    } catch (_) {}
  }

  Future<void> _cancelWhere(bool Function(int id) test) async {
    for (final p in await _plugin.pendingNotificationRequests()) {
      if (test(p.id)) await _plugin.cancel(id: p.id);
    }
    _pendingAt.removeWhere((id, _) => test(id));
  }

  /// Prayer, adhkar and daily reminders are scheduled separately, and
  /// together they can pass iOS's limit. Keep the soonest ones; the rest
  /// are scheduled again as the window rolls forward on later launches.
  Future<void> _trimForIos() async {
    if (defaultTargetPlatform != TargetPlatform.iOS) return;
    if (_pendingAt.length <= iosPendingLimit) return;
    final byTime = _pendingAt.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    for (final e in byTime.skip(iosPendingLimit)) {
      await _plugin.cancel(id: e.key);
      _pendingAt.remove(e.key);
    }
  }

  /// Replaces every pending adhkar reminder with [reminders].
  Future<void> scheduleAzkar(
    List<AzkarReminder> reminders, {
    required String Function(AzkarSession session) title,
    required String body,
  }) async {
    await _init();
    await _cancelWhere((id) => id >= azkarIdBase && id < extraIdBase);
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'azkar',
        'Morning & evening adhkar',
        channelDescription: 'A daily reminder to read the adhkar',
        icon: _icon,
        color: _brand,
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(presentSound: true),
    );
    for (final r in reminders) {
      _pendingAt[r.id] = r.at;
      await _plugin.zonedSchedule(
        id: r.id,
        scheduledDate: tz.TZDateTime.from(r.at, tz.UTC),
        title: title(r.session),
        body: body,
        payload: r.payload,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
    await _trimForIos();
  }

  /// Replaces every pending [ExtraReminder].
  Future<void> scheduleExtras(List<ExtraReminder> reminders) async {
    await _init();
    await _cancelWhere((id) => id >= extraIdBase);
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'daily',
        'Daily ayah, Friday & Ramadan',
        channelDescription: 'Ayah of the day, Friday and suhoor reminders',
        icon: _icon,
        color: _brand,
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(presentSound: true),
    );
    for (final r in reminders) {
      _pendingAt[r.id] = r.at;
      await _plugin.zonedSchedule(
        id: r.id,
        scheduledDate: tz.TZDateTime.from(r.at, tz.UTC),
        title: r.title,
        body: r.body,
        payload: r.payload,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
    await _trimForIos();
  }
}
