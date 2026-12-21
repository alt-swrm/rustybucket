import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../l10n/gen/app_localizations.dart';
import '../src/rust/domain/forecast.dart';
import '../src/rust/domain/reminders.dart';

/// OS reminders, scheduled while the vault is unlocked (the database can't
/// be read while locked) and replaced on every reschedule. The text names
/// no vehicle or job: notifications show on the lock screen.
///
/// Scheduling works on Android only; desktops get the in-app banners.
class ReminderNotifications {
  ReminderNotifications._();
  static final instance = ReminderNotifications._();

  static const _prefKey = 'notifications_enabled';
  static const _mileageId = 1;
  static const _maintenanceId = 2;

  /// Reminders go off at this local hour.
  static const _hour = 10;

  /// Maintenance reminder this many days before the due date.
  static const _daysBefore = 7;

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  bool get supported => Platform.isAndroid;

  Future<bool> enabled() async =>
      supported &&
      ((await SharedPreferences.getInstance()).getBool(_prefKey) ?? true);

  /// Turning on asks for the permission; returns whether it's on.
  Future<bool> setEnabled(bool on) async {
    final prefs = await SharedPreferences.getInstance();
    if (on && supported) {
      await _init();
      final granted = await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
      on = granted ?? false;
    }
    await prefs.setBool(_prefKey, on);
    if (!on && supported) await _cancel();
    return on;
  }

  Future<void> _init() async {
    if (_ready) return;
    tz_data.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    _ready = true;
  }

  Future<void> _cancel() async {
    await _init();
    await _plugin.cancel(id: _mileageId);
    await _plugin.cancel(id: _maintenanceId);
  }

  /// [today] is the local date; past times move to tomorrow so a reminder
  /// that's already due still nudges once.
  Future<void> reschedule(
    Reminders r,
    AppLocalizations l,
    DateTime today,
  ) async {
    if (!await enabled()) return;
    await _cancel();
    final tomorrow = DateTime(today.year, today.month, today.day + 1);

    DateTime at(String iso, {int daysBefore = 0}) {
      final d = DateTime.parse(iso);
      return DateTime(d.year, d.month, d.day - daysBefore, _hour);
    }

    DateTime atLeastTomorrow(DateTime t) => t.isBefore(tomorrow)
        ? DateTime(tomorrow.year, tomorrow.month, tomorrow.day, _hour)
        : t;

    final mileage = r.mileage.map((m) => at(m.dueDate)).toList()..sort();
    if (mileage.isNotEmpty) {
      await _schedule(
        _mileageId,
        atLeastTomorrow(mileage.first),
        l.notifMileageTitle,
        l.notifMileageBody,
        l,
      );
    }

    // The earliest heads-up that is still ahead; overdue items show in the app.
    final upcoming =
        r.maintenance
            .where((m) => m.status != DueStatus.overdue)
            .map((m) => at(m.dueDate, daysBefore: _daysBefore))
            .where((t) => !t.isBefore(tomorrow))
            .toList()
          ..sort();
    if (upcoming.isNotEmpty) {
      await _schedule(
        _maintenanceId,
        upcoming.first,
        l.notifMaintenanceTitle,
        l.notifMaintenanceBody,
        l,
      );
    }
  }

  Future<void> _schedule(
    int id,
    DateTime localTime,
    String title,
    String body,
    AppLocalizations l,
  ) => _plugin.zonedSchedule(
    id: id,
    scheduledDate: tz.TZDateTime.from(localTime.toUtc(), tz.UTC),
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        'reminders',
        l.notifChannel,
        visibility: NotificationVisibility.public,
      ),
    ),
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    title: title,
    body: body,
  );
}
