import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:protein_calculator/core/background_changes.dart';
import 'package:protein_calculator/core/database/app_database.dart';
import 'package:protein_calculator/core/database/products_dao.dart';
import 'package:protein_calculator/core/database/protein_amounts.dart';
import 'package:protein_calculator/core/domain/daily_routine.dart';
import 'package:protein_calculator/core/domain/day_slot.dart';
import 'package:protein_calculator/core/domain/slot_reminder.dart';
import 'package:protein_calculator/core/formatting.dart';
import 'package:protein_calculator/core/theme.dart';
import 'package:protein_calculator/core/watch/watch_sync.dart';
import 'package:protein_calculator/l10n/app_localizations.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

/// Notifications of the daily routines of the products, see [DailyRoutine],
/// and of the reminders of the parts of the day left empty, see
/// [SlotReminder].
///
/// Android shows them at their time, even when the app is closed: the app
/// only plans them. Without notifications (web, tests),
/// [RoutineNotifications.none] plans nothing.
abstract interface class RoutineNotifications {
  /// Does nothing.
  const factory RoutineNotifications.none() = _NoNotifications;

  /// Plans the notifications of the [products] having a routine, in the
  /// language of [l10n], replacing those planned before.
  Future<void> schedule(List<Product> products, AppLocalizations l10n);

  /// Plans the reminders [planned], in the language of [l10n], cancelling
  /// the others planned before, and removes those of [outdated] if they
  /// show. Those already planned are kept, unless [replace]: their texts, or
  /// whether they show at their exact time, changed.
  Future<void> scheduleSlotReminders(
    List<SlotReminder> planned,
    List<SlotReminder> outdated,
    AppLocalizations l10n, {
    required bool replace,
  });

  /// Whether the notifications of each routine can show.
  Future<NotificationStatus> status();

  /// Asks the user to allow notifications, if not done yet. Completes with
  /// whether they are allowed. After two refusals, Android no longer asks:
  /// only the settings can allow them, see [openSettings].
  Future<bool> requestPermission();

  /// Opens the notification settings of the app in Android.
  Future<void> openSettings();

  /// Opens the page of Android allowing the app to show notifications at
  /// their exact time, if not allowed yet. Completes with whether it is.
  Future<bool> requestExactAlarms();
}

/// Whether notifications can show: those of the app, and those of each
/// routine and of the reminders, which the user can turn off one by one in
/// Android.
@immutable
class NotificationStatus {
  const NotificationStatus({
    required this.allowed,
    this.blocked = const {},
    this.slotRemindersBlocked = false,
    this.exact = true,
  });

  /// Notifications that always show, where there are none to turn off.
  static const all = NotificationStatus(allowed: true);

  /// Whether the app may show notifications at all.
  final bool allowed;

  /// Routines whose notifications are turned off.
  final Set<DailyRoutine> blocked;

  /// Whether the reminders of the parts of the day are turned off.
  final bool slotRemindersBlocked;

  /// Whether notifications show at their exact time. Otherwise, Android may
  /// delay them by hours.
  final bool exact;

  /// Whether the notifications of [routine] show.
  bool shows(DailyRoutine routine) => allowed && !blocked.contains(routine);

  /// Whether the reminders of the parts of the day show.
  bool get showsSlotReminders => allowed && !slotRemindersBlocked;

  @override
  bool operator ==(Object other) =>
      other is NotificationStatus &&
      other.allowed == allowed &&
      setEquals(other.blocked, blocked) &&
      other.slotRemindersBlocked == slotRemindersBlocked &&
      other.exact == exact;

  @override
  int get hashCode => Object.hash(
    allowed,
    Object.hashAllUnordered(blocked),
    slotRemindersBlocked,
    exact,
  );
}

const _remindersChannel = 'routine_reminders';
const _autoAddsChannel = 'routine_auto_adds';
const _slotRemindersChannel = 'slot_reminders';
const _addAction = 'add';
const _removeAction = 'remove';

/// The notifications of Android, or none on other platforms.
Future<RoutineNotifications> openRoutineNotifications() async {
  if (kIsWeb || !Platform.isAndroid) return const RoutineNotifications.none();
  tz.initializeTimeZones();
  try {
    final zone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(zone.identifier));
  } on Object catch (error, stack) {
    // Unknown zone: times stay in UTC, off by the offset of the zone.
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'notifications',
      ),
    );
  }
  final plugin = FlutterLocalNotificationsPlugin();
  await plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('ic_notification'),
    ),
    onDidReceiveBackgroundNotificationResponse: onNotificationAction,
  );
  return _AndroidNotifications(plugin);
}

/// Runs the button tapped in a notification: adds the product of a
/// reminder, or removes the entry a product added on its own.
///
/// Android runs it apart from the app, which may be closed: it opens the
/// data itself, then tells the app if it runs, see
/// [listenToBackgroundChanges], and the watch.
@pragma('vm:entry-point')
Future<void> onNotificationAction(NotificationResponse response) async {
  final productId = int.tryParse(response.payload ?? '');
  final action = response.actionId;
  if (productId == null || (action != _addAction && action != _removeAction)) {
    return;
  }
  DartPluginRegistrant.ensureInitialized();
  final db = AppDatabase.open();
  try {
    final now = DateTime.now();
    if (action == _addAction) {
      final product = await db.productsDao.getProduct(productId);
      if (product != null) {
        await db.entriesDao.addPortion(product, createdAt: now);
        await dismissFilledSlotReminders(db, now);
      }
    } else {
      await db.entriesDao.removeRoutineEntry(productId, now);
    }
    await updateWatch(db, now);
  } finally {
    await db.close();
  }
  notifyBackgroundChange();
}

/// Removes the reminders, planned or showing, of the parts of the day no
/// longer empty, from the app day before the one of [now] (see
/// [slotReminderDayKeys]), after an addition made apart from the app, which
/// may be closed: when it runs, it plans them all again anyway. An addition
/// from the watch keeps the time it was made on the watch, maybe the day
/// before.
///
/// Only reports a failure: the addition is made.
Future<void> dismissFilledSlotReminders(AppDatabase db, DateTime now) async {
  if (kIsWeb || !Platform.isAndroid) return;
  try {
    // Turned off, there are none: the app removed them.
    if (!await db.settingsDao.getSlotReminders()) return;
    final plugin = FlutterLocalNotificationsPlugin();
    final filled = await db.entriesDao.filledSlotsFrom(
      slotReminderDayKeys(now).first,
    );
    for (final (dayKey, slot) in filled) {
      await plugin.cancel(id: SlotReminder(dayKey, slot).id);
    }
  } on Object catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'notifications',
      ),
    );
  }
}

class _NoNotifications implements RoutineNotifications {
  const _NoNotifications();

  @override
  Future<void> schedule(List<Product> products, AppLocalizations l10n) async {}

  @override
  Future<void> scheduleSlotReminders(
    List<SlotReminder> planned,
    List<SlotReminder> outdated,
    AppLocalizations l10n, {
    required bool replace,
  }) async {}

  @override
  Future<NotificationStatus> status() async => NotificationStatus.all;

  /// Nothing to allow.
  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> openSettings() async {}

  @override
  Future<bool> requestExactAlarms() async => true;
}

class _AndroidNotifications implements RoutineNotifications {
  _AndroidNotifications(this._plugin);

  final FlutterLocalNotificationsPlugin _plugin;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  static const _settings = MethodChannel('protein_calculator/settings');

  @override
  Future<NotificationStatus> status() async {
    final android = _android;
    if (android == null) return NotificationStatus.all;
    // Channels exist once a notification of theirs was planned.
    final channels = await android.getNotificationChannels() ?? const [];
    bool off(String id) => channels.any(
      (channel) => channel.id == id && channel.importance == Importance.none,
    );
    return NotificationStatus(
      allowed: await android.areNotificationsEnabled() ?? false,
      blocked: {
        if (off(_remindersChannel)) DailyRoutine.reminder,
        if (off(_autoAddsChannel)) DailyRoutine.autoAdd,
      },
      slotRemindersBlocked: off(_slotRemindersChannel),
      exact: await android.canScheduleExactNotifications() ?? false,
    );
  }

  @override
  Future<bool> requestPermission() async =>
      await _android?.requestNotificationsPermission() ?? false;

  @override
  Future<void> openSettings() =>
      _settings.invokeMethod<void>('openNotificationSettings');

  @override
  Future<bool> requestExactAlarms() async =>
      await _android?.requestExactAlarmsPermission() ?? false;

  @override
  Future<void> schedule(List<Product> products, AppLocalizations l10n) async {
    final routines = {
      for (final product in products)
        if (product.activeRoutineMinutes != null) product.id: product,
    };
    // Only those of products without a routine any more are cancelled: a
    // notification on screen stays until it is replaced.
    for (final pending in await _plugin.pendingNotificationRequests()) {
      if (!isSlotReminderId(pending.id) && !routines.containsKey(pending.id)) {
        await _plugin.cancel(id: pending.id);
      }
    }
    final mode = await _scheduleMode();
    for (final product in routines.values) {
      await _schedule(product, l10n, mode);
    }
  }

  @override
  Future<void> scheduleSlotReminders(
    List<SlotReminder> planned,
    List<SlotReminder> outdated,
    AppLocalizations l10n, {
    required bool replace,
  }) async {
    final ids = {for (final reminder in planned) reminder.id};
    final kept = <int>{};
    for (final pending in await _plugin.pendingNotificationRequests()) {
      if (!isSlotReminderId(pending.id)) continue;
      if (ids.contains(pending.id)) {
        kept.add(pending.id);
      } else {
        await _plugin.cancel(id: pending.id);
      }
    }
    for (final reminder in outdated) {
      await _plugin.cancel(id: reminder.id);
    }
    final mode = await _scheduleMode();
    for (final reminder in planned) {
      if (!replace && kept.contains(reminder.id)) continue;
      final time = reminder.time;
      await _plugin.zonedSchedule(
        id: reminder.id,
        title: switch (reminder.slot) {
          DaySlot.morning => l10n.slotReminderMorning,
          DaySlot.afternoon => l10n.slotReminderAfternoon,
          DaySlot.evening => l10n.slotReminderEvening,
        },
        body: l10n.slotReminderBody,
        scheduledDate: tz.TZDateTime(
          tz.local,
          time.year,
          time.month,
          time.day,
          time.hour,
        ),
        androidScheduleMode: mode,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _slotRemindersChannel,
            l10n.notificationChannelSlotReminders,
            icon: 'ic_notification',
            color: ProteinColors.brandAccent,
            category: AndroidNotificationCategory.reminder,
          ),
        ),
      );
    }
  }

  /// At their exact time when allowed. Otherwise Android may delay them by
  /// up to three quarters of the time left: hours for a time set the day
  /// before.
  Future<AndroidScheduleMode> _scheduleMode() async =>
      await _android?.canScheduleExactNotifications() ?? false
      ? AndroidScheduleMode.exactAllowWhileIdle
      : AndroidScheduleMode.inexactAllowWhileIdle;

  Future<void> _schedule(
    Product product,
    AppLocalizations l10n,
    AndroidScheduleMode mode,
  ) {
    final reminder = product.routine == DailyRoutine.reminder;
    final grams = formatProtein(product.amount.proteinGrams, l10n.localeName);
    return _plugin.zonedSchedule(
      id: product.id,
      title: product.name,
      body: reminder
          ? l10n.notificationReminderBody(grams)
          : l10n.notificationAutoAddBody(grams),
      payload: '${product.id}',
      scheduledDate: _next(product.routineMinutes!),
      matchDateTimeComponents: DateTimeComponents.time,
      androidScheduleMode: mode,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          reminder ? _remindersChannel : _autoAddsChannel,
          reminder
              ? l10n.notificationChannelReminders
              : l10n.notificationChannelAutoAdds,
          icon: 'ic_notification',
          color: ProteinColors.brandAccent,
          category: reminder
              ? AndroidNotificationCategory.reminder
              : AndroidNotificationCategory.status,
          actions: [
            AndroidNotificationAction(
              reminder ? _addAction : _removeAction,
              reminder ? l10n.notificationAdd : l10n.notificationRemove,
            ),
          ],
        ),
      ),
    );
  }

  /// Next local moment at the time of day [minutes].
  static tz.TZDateTime _next(int minutes) {
    final now = tz.TZDateTime.now(tz.local);
    final today = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      minutes ~/ 60,
      minutes % 60,
    );
    return today.isAfter(now)
        ? today
        : tz.TZDateTime(
            tz.local,
            now.year,
            now.month,
            now.day + 1,
            minutes ~/ 60,
            minutes % 60,
          );
  }
}
