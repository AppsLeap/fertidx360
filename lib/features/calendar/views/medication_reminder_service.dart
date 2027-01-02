import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

// Adjust this path to where the view model lives.
import 'calendar_viewmodel.dart';

/// On-device medication and period reminders.
class MedicationReminderService {
  MedicationReminderService._();
  static final instance = MedicationReminderService._();

  static const _payload = 'medication_reminder'; // marks our reminders
  static const _daysAhead = 30;
  static const _periodDays = 30;
  static const _periodHour = 11;
  static const _maxPending = 60; // iOS keeps at most 64.

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  Future<void> _queue = Future.value();

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  /// Runs calls one at a time, so permissions are never requested twice.
  Future<void> _run(Future<void> Function() task) =>
      _queue = _queue.then((_) => task()).catchError((Object e, StackTrace s) {
        debugPrint('[MedicationReminderService] Failed: $e\n$s');
      });

  Future<void> _init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    final zone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(zone.identifier));

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
    );

    await _android?.requestNotificationsPermission();
    if (await _android?.canScheduleExactNotifications() == false) {
      await _android?.requestExactAlarmsPermission();
    }
    _ready = true;
  }

  Future<void> sync(
      Map<String, Map<String, dynamic>> logs, {
        required List<Medication> profileMedications,
        DateTime? periodDue,
      }) {
    final copy = Map<String, Map<String, dynamic>>.from(logs);
    final meds = List<Medication>.from(profileMedications);
    return _run(() => _schedule(copy, meds, periodDue));
  }

  /// Newest log wins per name; the profile overrides the logs.
  List<Medication> _merge(
      Map<String, Map<String, dynamic>> logs, List<Medication> profile) {
    final byName = <String, List<Medication>>{};
    void addGroup(Iterable<Medication> meds) {
      final group = <String, List<Medication>>{};
      for (final m in meds) {
        group.putIfAbsent(m.name.trim().toLowerCase(), () => []).add(m);
      }
      byName.addAll(group);
    }

    for (final date in logs.keys.toList()..sort()) {
      addGroup((logs[date]!['medications_taken'] as List? ?? const []).map(
              (raw) => Medication.fromJson(Map<String, dynamic>.from(raw as Map))));
    }
    addGroup(profile);
    return byName.values.expand((m) => m).toList();
  }

  Future<void> _schedule(Map<String, Map<String, dynamic>> logs,
      List<Medication> profile, DateTime? periodDue) async {
    await _init();
    await _cancelMine();

    final now = tz.TZDateTime.now(tz.local);
    final today = DateTime(now.year, now.month, now.day);

    // Daily at 11 AM from the predicted date until a new period is logged.
    final period = <tz.TZDateTime>[];
    if (periodDue != null) {
      final first = periodDue.isAfter(today) ? periodDue : today;
      for (var i = 0; i < _periodDays; i++) {
        final at = tz.TZDateTime(
            tz.local, first.year, first.month, first.day + i, _periodHour);
        if (at.isAfter(now)) period.add(at);
      }
    }

    final due = <(tz.TZDateTime, Medication)>[];
    final medications = _merge(logs, profile);
    for (final m in medications) {
      final parts = m.reminderTime.split(':');
      final hour = int.tryParse(parts.first);
      final minute = parts.length > 1 ? int.tryParse(parts[1]) : null;
      if (hour == null || minute == null) {
        debugPrint('[MedicationReminderService] Bad time for ${m.name}.');
        continue;
      }

      for (var i = 0; i < _daysAhead; i++) {
        final day = DateTime(now.year, now.month, now.day + i);
        if (!m.isDueOn(day)) continue;
        final at = tz.TZDateTime(
            tz.local, day.year, day.month, day.day, hour, minute);
        if (at.isAfter(now)) due.add((at, m));
      }
    }
    due.sort((a, b) => a.$1.compareTo(b.$1));

    var id = 1000;
    for (final (at, m) in due.take(_maxPending - period.length)) {
      await _zoned(id++, at, 'Medication reminder',
          'Time to take ${m.name} (${m.dosage})');
    }

    var periodId = 2000;
    for (final at in period) {
      await _zoned(periodId++, at, 'Period check',
          'Has your period started? Log your actual period date.');
    }

    debugPrint('[MedicationReminderService] now: $now, '
        'medications: ${medications.length}, '
        'medication reminders: ${id - 1000}, '
        'next: ${due.isEmpty ? 'none' : due.first.$1}, '
        'period reminders: ${period.length}, period due: $periodDue');
  }

  Future<void> _zoned(int id, tz.TZDateTime at, String title, String body,
      {String payload = _payload}) async {
    final exact = await _android?.canScheduleExactNotifications() ?? true;
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: at,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'medication_reminders',
          'Medication reminders',
          importance: Importance.max,
          priority: Priority.high,
          visibility: NotificationVisibility.private,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      payload: payload,
    );
  }

  /// For testing only: fires in one minute.
  Future<void> sendTest() => _run(() async {
    await _init();
    await _zoned(
        999,
        tz.TZDateTime.now(tz.local).add(const Duration(minutes: 1)),
        'Test reminder',
        'Notifications are working.',
        payload: 'test');
    debugPrint('[MedicationReminderService] Test scheduled.');
  });

  Future<void> _cancelMine() async {
    for (final p in await _plugin.pendingNotificationRequests()) {
      if (p.payload == _payload) await _plugin.cancel(id: p.id);
    }
  }

  /// Call on logout.
  Future<void> cancelAll() => _run(() async {
    await _init();
    await _cancelMine();
  });
}
