import 'dart:async';
import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../analytics/analytics_service.dart';
import '../firebase/firebase_bootstrap.dart';
import '../storage/save_service.dart';
import 'reminder_plan.dart';

/// Phone notifications: reminders scheduled on the device (daily reward,
/// come back) and, on Android, messages sent from the Firebase console to
/// the `all` topic.
///
/// Must not import `lib/game/`.
class NotificationService with WidgetsBindingObserver {
  NotificationService._();

  /// The single instance.
  static final NotificationService instance = NotificationService._();

  static const _reminders = AndroidNotificationChannel(
    'reminders',
    'Reminders',
    description: 'Daily reward and come-back reminders',
  );
  static const _news = AndroidNotificationChannel(
    'news',
    'News & events',
    description: 'New levels, events and announcements',
    importance: Importance.high,
  );

  /// Firebase topic every player with notifications on is subscribed to.
  static const String topic = 'all';

  final _plugin = FlutterLocalNotificationsPlugin();
  final _analytics = AnalyticsService();
  bool _ready = false;

  bool get _supported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  bool get _enabled => SaveService.instance.loadSettings().notifications;

  /// Sets up the plugin, time zone and push messages, then plans reminders.
  /// Safe to call once at start-up; never throws.
  Future<void> init() async {
    if (!_supported || _ready) return;
    try {
      tzdata.initializeTimeZones();
      try {
        final local = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(local.identifier));
      } catch (_) {
        // Unknown zone: tz.local stays UTC, reminders are just shifted.
      }
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_notification'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (r) => _opened(r.payload),
      );
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.createNotificationChannel(_reminders);
      await android?.createNotificationChannel(_news);
      _ready = true;

      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        _opened(launch!.notificationResponse?.payload);
      }
      WidgetsBinding.instance.addObserver(this);
      await _initPush();
      await reschedule();
    } catch (e) {
      debugPrint('Notifications unavailable: $e');
    }
  }

  /// Replaces the planned reminders (or clears them when turned off).
  Future<void> reschedule() async {
    if (!_ready) return;
    try {
      for (final id in ReminderPlan.ids) {
        await _plugin.cancel(id: id);
      }
      if (!_enabled) return;
      final plan = ReminderPlan.build(
        now: DateTime.now(),
        level: SaveService.instance.currentLevel,
      );
      for (final r in plan) {
        await _plugin.zonedSchedule(
          id: r.id,
          scheduledDate: tz.TZDateTime(
            tz.local,
            r.at.year,
            r.at.month,
            r.at.day,
            r.at.hour,
          ),
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              _reminders.id,
              _reminders.name,
              channelDescription: _reminders.description,
            ),
            iOS: const DarwinNotificationDetails(),
          ),
          // Inexact: no special alarm permission needed.
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: r.title,
          body: r.body,
          payload: r.kind,
        );
      }
    } catch (e) {
      debugPrint('Could not schedule reminders: $e');
    }
  }

  /// Asks once, after the first few levels, whether the game may send
  /// notifications.
  Future<void> maybeAskPermission() async {
    if (!_ready) return;
    final save = SaveService.instance;
    if (!ReminderPlan.shouldAsk(
      level: save.currentLevel,
      asked: save.notificationsAsked,
    )) {
      return;
    }
    await save.setNotificationsAsked();
    await requestPermission();
  }

  /// Shows the system permission prompt. Returns whether it was granted.
  Future<bool> requestPermission() async {
    if (!_ready) return false;
    bool? granted;
    try {
      if (Platform.isAndroid) {
        granted = await _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestNotificationsPermission();
      } else if (Platform.isIOS) {
        granted = await _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, badge: true, sound: true);
      }
    } catch (_) {}
    _analytics.notificationPermission(granted ?? false);
    return granted ?? false;
  }

  /// Called when the player turns notifications on or off in Settings.
  Future<void> setEnabled(bool on) async {
    if (!_ready) return;
    if (on) await requestPermission();
    await reschedule();
    await _syncTopic(on);
  }

  // ── Firebase Cloud Messaging (Android for now) ────────────────────────────

  Future<void> _initPush() async {
    // iOS needs an APNs key in Firebase first; Android works as is.
    if (!Platform.isAndroid || !FirebaseBootstrap.isReady) return;
    final fm = FirebaseMessaging.instance;
    await _syncTopic(_enabled);
    // While the game is open, show messages ourselves (the system only shows
    // them when the app is in the background).
    FirebaseMessaging.onMessage.listen((m) {
      final n = m.notification;
      if (n == null || !_enabled) return;
      unawaited(
        _plugin.show(
          id: m.hashCode & 0x7fffffff,
          title: n.title,
          body: n.body,
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              _news.id,
              _news.name,
              channelDescription: _news.description,
              importance: Importance.high,
              priority: Priority.high,
            ),
          ),
          payload: 'news',
        ),
      );
    });
    FirebaseMessaging.onMessageOpenedApp.listen((_) => _opened('news'));
    final first = await fm.getInitialMessage();
    if (first != null) _opened('news');
  }

  Future<void> _syncTopic(bool on) async {
    if (!Platform.isAndroid || !FirebaseBootstrap.isReady) return;
    try {
      final fm = FirebaseMessaging.instance;
      if (on) {
        await fm.subscribeToTopic(topic);
      } else {
        await fm.unsubscribeFromTopic(topic);
      }
    } catch (e) {
      debugPrint('Push topic update failed: $e');
    }
  }

  void _opened(String? kind) => _analytics.notificationOpen(kind ?? 'unknown');

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Re-plan when the player leaves, so reminders count from their last
    // visit and name the level they are on.
    if (state == AppLifecycleState.paused) unawaited(reschedule());
  }
}
