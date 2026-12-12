import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../core/constants/app_info.dart';
import '../../domain/services/notification_service.dart';

/// System notifications for new chapters and episodes.
///
/// Every platform call is best-effort: the app still works when a channel is
/// blocked, a platform lacks support, or the app runs in a test harness.
class LocalNotificationService implements NotificationService {
  LocalNotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const int _updateNotificationId = 4210;
  static const String _channelId = 'animediabrah_library_updates';

  final FlutterLocalNotificationsPlugin _plugin;
  Future<bool>? _initialization;

  @override
  Future<void> initialize() async {
    final pending = _initialization;
    if (pending != null) {
      await pending;
      return;
    }

    final future = _initializeOnce();
    _initialization = future;
    final ok = await future;
    if (!ok) {
      _initialization = null;
    }
  }

  Future<bool> _initializeOnce() async {
    try {
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      const windows = WindowsInitializationSettings(
        appName: AppInfo.name,
        appUserModelId: 'AnimediaBrah.AnimediaBrah',
        guid: '5f7f0f5a-7f2e-4f3f-9f7a-6a1e0f9c2b31',
      );

      await _plugin.initialize(
        settings: const InitializationSettings(
          android: android,
          windows: windows,
        ),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> requestPermission() async {
    if (!Platform.isAndroid) {
      return true;
    }

    try {
      await initialize();
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final granted = await android?.requestNotificationsPermission();
      return granted ?? true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> showLibraryUpdate({
    required int newChapterCount,
    required String body,
  }) async {
    try {
      await initialize();
      final title = newChapterCount == 1
          ? 'New chapter in your library'
          : 'New chapters in your library';

      await _plugin.show(
        id: _updateNotificationId,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            'Library updates',
            channelDescription: 'New chapters and episodes in your library',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
          windows: WindowsNotificationDetails(),
        ),
        payload: '/library',
      );
    } catch (_) {
      // Notifications are a convenience, never a hard dependency.
    }
  }
}
