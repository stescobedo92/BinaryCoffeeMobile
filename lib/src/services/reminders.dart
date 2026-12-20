import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../state/daily_article.dart';

/// Daily notification with an article of the archive. The next two weeks are
/// scheduled each time the app opens, so nothing has to run in the background.
class ReminderService {
  static const days = 14;

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  /// Linux and the browser cannot schedule notifications.
  static bool get supported =>
      !kIsWeb &&
      const {
        TargetPlatform.android,
        TargetPlatform.iOS,
        TargetPlatform.macOS,
        TargetPlatform.windows,
      }.contains(defaultTargetPlatform);

  /// [onOpen] gets the name of the article when a notification is tapped, also
  /// when the tap started the app.
  Future<void> start(void Function(String postName) onOpen) async {
    if (!supported || _ready) return;
    void open(NotificationResponse? response) {
      final name = response?.payload;
      if (name != null && name.isNotEmpty) onOpen(name);
    }

    const apple = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_coffee'),
        iOS: apple,
        macOS: apple,
        windows: WindowsInitializationSettings(
          appName: 'Binary Coffee',
          appUserModelId: 'dev.binarycoffee.BinaryCoffee',
          guid: '0e7c9a3b-5f1d-4c62-9b0e-6f2a8d41c7e5',
        ),
      ),
      onDidReceiveNotificationResponse: open,
    );
    _ready = true;
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      open(launch!.notificationResponse);
    }
  }

  Future<bool> requestPermission() async {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return await _plugin
                .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin
                >()
                ?.requestNotificationsPermission() ??
            false;
      case TargetPlatform.iOS:
        return await _plugin
                .resolvePlatformSpecificImplementation<
                  IOSFlutterLocalNotificationsPlugin
                >()
                ?.requestPermissions(alert: true, sound: true) ??
            false;
      case TargetPlatform.macOS:
        return await _plugin
                .resolvePlatformSpecificImplementation<
                  MacOSFlutterLocalNotificationsPlugin
                >()
                ?.requestPermissions(alert: true, sound: true) ??
            false;
      default:
        return true;
    }
  }

  Future<void> schedule(
    List<DailyPick> plan, {
    required String title,
    required String channel,
  }) async {
    if (!_ready) return;
    await _plugin.cancelAll();
    final details = NotificationDetails(
      android: AndroidNotificationDetails('daily_article', channel),
      iOS: const DarwinNotificationDetails(),
      macOS: const DarwinNotificationDetails(),
      windows: const WindowsNotificationDetails(),
    );
    for (final (id, pick) in plan.indexed) {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: pick.post.title,
        payload: pick.post.name,
        // An absolute moment: there is no need to know the time zone name.
        scheduledDate: tz.TZDateTime.from(pick.when, tz.UTC),
        notificationDetails: details,
        // Some minutes of delay are fine and need no special permission.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  Future<void> cancel() async {
    if (_ready) await _plugin.cancelAll();
  }
}
