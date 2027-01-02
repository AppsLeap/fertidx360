import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show TimeOfDay;

// Adjust these paths to match your project.
import 'medication_reminder_service.dart';
import 'package:ferti_360/storage/api_client.dart';
import 'package:ferti_360/storage/storage.dart';
import 'package:ferti_360/features/onboarding/views/onboarding_api_service.dart';
import 'package:ferti_360/features/onboarding/views/medication_viewmodel.dart';

enum CyclePhase { none, period, predictedPeriod, fertile, ovulation }

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Reads only the yyyy-MM-dd part, so a UTC timestamp never shifts the day.
DateTime? parseDate(dynamic value) {
  final text = value?.toString() ?? '';
  if (text.length < 10) return null;
  final parsed = DateTime.tryParse(text.substring(0, 10));
  return parsed == null ? null : dateOnly(parsed);
}

String dateKey(DateTime d) => '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

int daysBetween(DateTime from, DateTime to) =>
    DateTime.utc(to.year, to.month, to.day)
        .difference(DateTime.utc(from.year, from.month, from.day))
        .inDays;

/// Standard calendar-method estimates. The profile API does not send these.
abstract final class CycleRules {
  static const int lutealDays = 14;
  static const int fertileDaysBeforeOvulation = 5;
  static const int fertileDaysAfterOvulation = 1;
  static const int preMenstrualDays = 7;
  static const int postMenstrualDays = 5;

  /// Bleeding this many days after a period ends still belongs to it.
  static const int sameBleedGapDays = 2;
}

class Medication {
  final String name;
  final String dosage;
  final String reminderTime;
  final String frequency;
  final DateTime? start;
  final DateTime? end;
  final Set<int> weekdays; // 1 = Monday ... 7 = Sunday
  final int? intervalDays;

  Medication.fromJson(Map<String, dynamic> json)
      : name = json['name']?.toString() ?? '',
        dosage = json['dosage']?.toString() ?? '',
        reminderTime = json['reminderTime']?.toString() ?? '',
        frequency = json['frequencyType']?.toString() ?? '',
        start = parseDate(json['startDate']),
        end = parseDate(json['endDate']),
        weekdays = (json['weekdays'] as List? ?? const [])
            .whereType<num>()
            .map((n) => n.toInt())
            .toSet(),
        intervalDays = (json['intervalDays'] as num?)?.toInt();

  bool isDueOn(DateTime day) {
    final from = start;
    if (from == null || day.isBefore(from)) return false;
    if (end != null && day.isAfter(end!)) return false;
    if (weekdays.isNotEmpty) return weekdays.contains(day.weekday);
    final interval = intervalDays ?? 0;
    if (interval > 0) return daysBetween(from, day) % interval == 0;
    return frequency.toLowerCase().contains('daily') ||
        frequency == 'Every day';
  }

  /// The editable model used by the medication screens. Missing or unknown
  /// values get defaults, so no medication is dropped from the list.
  MedicationSchedule toSchedule() {
    final time = reminderTime.split(':');
    final from = start ?? dateOnly(DateTime.now());

    // The editor's dropdown only accepts its own frequency options.
    var type = frequency;
    if (!MedicationEditorViewModel.frequencyOptions.contains(type)) {
      if (weekdays.isNotEmpty) {
        type = 'Specific weekdays';
      } else if ((intervalDays ?? 1) > 1) {
        type = 'Custom interval';
      } else {
        type = 'Every day';
      }
    }

    return MedicationSchedule(
      name: name,
      dosage: dosage,
      frequencyType: type,
      startDate: from,
      endDate: end ?? DateTime(from.year, from.month, from.day + 30),
      reminderTime: TimeOfDay(
        hour: int.tryParse(time.first) ?? 8,
        minute: time.length > 1 ? int.tryParse(time[1]) ?? 0 : 0,
      ),
      intervalDays: intervalDays,
      weekdays: weekdays.toList()..sort(),
    );
  }
}

class CalendarViewModel extends ChangeNotifier {
  CalendarViewModel({OnboardingApiService? api})
      : _api = api ?? OnboardingApiService() {
    Storage.profileVersion.addListener(_onProfileChanged);
  }

  final OnboardingApiService _api;

  bool isLoading = true;
  String? errorMessage;
  String? logsError;

  int cycleLength = 0;
  int periodDuration = 0;
  List<Medication> medications = [];
  Map<String, List<String>> usualSymptoms = {};

  final DateTime today = dateOnly(DateTime.now());
  late DateTime selectedDay = today;
  late DateTime focusedDay = today;

  /// The period date given at onboarding.
  DateTime? _baselineStart;

  /// `first_day_of_period` as stored in the profile.
  DateTime? _profileLastPeriod;

  /// Daily logs from the server, keyed by yyyy-MM-dd.
  final Map<String, Map<String, dynamic>> _logs = {};

  /// Every known period start, oldest first.
  List<DateTime> _periodStarts = [];

  bool _disposed = false;

  /// Medications in the form the daily log and medication screens edit.
  List<MedicationSchedule> get medicationSchedules =>
      medications.map((m) => m.toSchedule()).toList();

  Future<void> load() async {
    isLoading = true;
    errorMessage = null;
    logsError = null;
    _notify();

    try {
      final stored = await Storage.getProfileData();
      if (stored == null) {
        errorMessage = 'No profile found. Please sign in again.';
      } else {
        // Works with the full API response or only its "data" object.
        final nested = stored['data'];
        _applyProfile({
          if (nested is Map) ...Map<String, dynamic>.from(nested),
          ...stored,
        });
        await _loadLogs();
        if (_periodStarts.isEmpty || cycleLength <= 0 || periodDuration <= 0) {
          errorMessage = 'Add your last period date, cycle length and period '
              'duration to see your calendar.';
        }
      }
    } catch (e) {
      debugPrint('[CalendarViewModel] Failed to load profile: $e');
      errorMessage = 'Could not load your calendar. Please try again.';
    }

    isLoading = false;
    _notify();
  }

  /// Re-reads the profile after any screen changes it.
  Future<void> _onProfileChanged() async {
    if (isLoading) return;
    final stored = await Storage.getProfileData();
    if (stored == null || _disposed) return;
    _applyProfile(stored);
    errorMessage =
    _periodStarts.isEmpty || cycleLength <= 0 || periodDuration <= 0
        ? 'Add your last period date, cycle length and period '
        'duration to see your calendar.'
        : null;
    if (logsError == null) _syncReminders();
    _notify();
  }

  void _applyProfile(Map<String, dynamic> p) {
    _baselineStart = parseDate(
        p['onboarding_period_start'] ?? p['first_day_of_period']);
    _profileLastPeriod = parseDate(p['first_day_of_period']);

    cycleLength = (p['cycle_length'] as num?)?.toInt() ?? 0;
    periodDuration = (p['period_duration'] as num?)?.toInt() ?? 0;

    medications = (p['medications'] as List? ?? const [])
        .whereType<Map>()
        .map((m) => Medication.fromJson(Map<String, dynamic>.from(m)))
        .toList();

    final grouped = p['categorized_symptoms'];
    usualSymptoms = grouped is Map
        ? grouped.map((key, value) => MapEntry(key.toString(),
        (value as List? ?? const []).map((s) => s.toString()).toList()))
        : {};

    _periodStarts = _startsFrom(_logs);
  }

  Future<String> _token() async {
    final token = await Storage.getIdToken();
    if (token == null || token.isEmpty) {
      throw const OnboardingException('Please login again.');
    }
    return token;
  }

  /// Loads every log the calendar can show: the last 12 months.
  Future<void> _loadLogs() async {
    try {
      final response = await ApiClient.getDailyLogs(
        idToken: await _token(),
        from: dateKey(firstDay),
        to: dateKey(today),
      );
      _logs.clear();
      for (final row in response['data']['logs'] as List) {
        final date = parseDate(row['log_date']);
        if (date != null) {
          _logs[dateKey(date)] = _fromApi(Map<String, dynamic>.from(row));
        }
      }
      _periodStarts = _startsFrom(_logs);
      // Only after a successful load, so failures keep the old reminders.
      _syncReminders();
    } catch (e) {
      debugPrint('[CalendarViewModel] Failed to load daily logs: $e');
      logsError = 'Could not load your saved logs.';
    }
    _periodStarts = _startsFrom(_logs);
  }

  /// Reschedules the phone notifications from the latest data.
  void _syncReminders() {
    DateTime? due;
    if (_periodStarts.isNotEmpty && cycleLength > 0) {
      final s = _periodStarts.last;
      due = DateTime(s.year, s.month, s.day + cycleLength);
    }
    unawaited(MedicationReminderService.instance
        .sync(_logs, profileMedications: medications, periodDue: due));
  }

  /// Server field names to the ones the daily log modal uses.
  Map<String, dynamic> _fromApi(Map<String, dynamic> row) {
    String? text(dynamic v) => v == null || v == '' ? null : v.toString();
    return {
      'period_flow': text(row['period_flow']),
      'actual_period': text(row['actual_period']),
      'ovulation_test': row['ovulation_test'] == 'Positive',
      'ovulation_result': row['ovulation_test'],
      'mood': text(row['mood']),
      'sleep': row['sleep_hours']?.toString() ?? '',
      'weight': row['weight']?.toString() ?? '',
      'other_symptoms': row['notes']?.toString() ?? '',
      'symptoms': row['symptoms'] ?? [],
      'medications_taken': row['medications_taken'] ?? [],
      'is_locked': row['is_locked'] == true,
    };
  }

  Map<String, dynamic> _toApi(DateTime date, Map<String, dynamic> e) => {
    'log_date': dateKey(date),
    'period_flow': e['period_flow'] ?? '',
    'actual_period': e['actual_period'],
    'ovulation_test':
    e['ovulation_test'] == true ? 'Positive' : 'Negative',
    'mood': e['mood'] ?? '',
    'sleep_hours': double.tryParse('${e['sleep']}'),
    'weight': double.tryParse('${e['weight']}'),
    'symptoms': e['symptoms'] ?? [],
    'medications_taken': e['medications_taken'] ?? [],
    'notes': e['other_symptoms'] ?? '',
    'is_locked': e['is_locked'] == true,
  };

  Future<void> _postLog(DateTime date, Map<String, dynamic> entry) async {
    final response = await ApiClient.saveDailyLog(
      idToken: await _token(),
      log: _toApi(date, entry),
    );
    final data = response['data'];
    _logs[dateKey(date)] =
    data is Map ? _fromApi(Map<String, dynamic>.from(data)) : entry;
    _periodStarts = _startsFrom(_logs);
    _syncReminders();
    _notify();
  }

  /// Works out period starts from the onboarding date and logged flow.
  /// Any logged flow, including spotting, can start a period.
  List<DateTime> _startsFrom(Map<String, Map<String, dynamic>> logs) {
    final bleeding = <DateTime>[
      if (_baselineStart != null) _baselineStart!,
      for (final e in logs.entries)
        if (e.value['period_flow'] != null && parseDate(e.key) != null)
          parseDate(e.key)!,
      // An actual period date entered by the user also counts.
      for (final log in logs.values)
        if (parseDate(log['actual_period']) != null)
          parseDate(log['actual_period'])!,
    ]..sort();

    final starts = <DateTime>[];
    DateTime? lastBleed;
    for (final day in bleeding) {
      if (starts.isEmpty) {
        starts.add(day);
      } else {
        final s = starts.last;
        var end = DateTime(s.year, s.month, s.day + periodDuration - 1);
        if (lastBleed!.isAfter(end)) end = lastBleed;
        if (daysBetween(end, day) > CycleRules.sameBleedGapDays) {
          starts.add(day);
        }
      }
      lastBleed = day;
    }
    return starts;
  }

  /// Saves one day's log. Throws if saving fails.
  Future<void> saveLog(Map<String, dynamic> result) async {
    final date = dateOnly(result['date'] as DateTime);
    final entry = <String, dynamic>{...?_logs[dateKey(date)], ...result}
      ..remove('date');
    await _postLog(date, entry);
    await _syncPeriodDate();
  }

  // Keep the profile's latest period date in step with the logs.
  Future<void> _syncPeriodDate() async {
    if (_periodStarts.isNotEmpty && _periodStarts.last != _profileLastPeriod) {
      await updatePatient({
        if (_baselineStart != null)
          'onboarding_period_start': dateKey(_baselineStart!),
        'first_day_of_period': dateKey(_periodStarts.last),
      });
    }
  }

  /// Saves changes the modal reports as patient changes. The actual period
  /// date goes into that day's log, and so do new or edited medications.
  Future<void> updateFromDailyLog(
      DateTime day, Map<String, dynamic> changes) async {
    final patient = Map<String, dynamic>.from(changes);
    final actualPeriod = patient.remove('actual_period_date');
    final list = patient['medications'] as List?;
    final old = _logs[dateKey(day)];
    final entry = <String, dynamic>{
      ...?old,
      if (actualPeriod != null) 'actual_period': actualPeriod,
    };
    var logChanged = actualPeriod != null;

    if (list != null) {
      // The list holds only this day's medications, so merge the changes into
      // the full list instead of replacing it.
      String key(dynamic name) => name.toString().trim().toLowerCase();
      final shown = medicationSchedulesFor(day);
      final before = shown.map((m) => jsonEncode(m.toJson())).toSet();
      final kept = list.map((m) => key(m['name'])).toSet();
      final changed = <String>{
        for (final m in list)
          if (!before.contains(jsonEncode(m))) key(m['name']),
        for (final m in shown)
          if (!kept.contains(key(m.name))) key(m.name),
      };
      final updates = list.where((m) => changed.contains(key(m['name'])));

      patient['medications'] = [
        for (final m in medicationSchedules)
          if (!changed.contains(key(m.name))) m.toJson(),
        ...updates,
      ];

      final logged = old?['medications_taken'] as List? ?? const [];
      if (updates.isNotEmpty ||
          logged.any((m) => changed.contains(key(m['name'])))) {
        entry['medications_taken'] = [
          for (final m in logged)
            if (!changed.contains(key(m['name']))) m,
          ...updates,
        ];
        logChanged = true;
      }
    }

    // The log is saved before the patient update, so that a retry still sees
    // the medications as new.
    if (logChanged) await _postLog(dateOnly(day), entry);
    if (patient.isNotEmpty) await updatePatient(patient);
    if (actualPeriod != null) await _syncPeriodDate();
  }

  /// Calls the update patient API, then refreshes the calendar.
  Future<void> updatePatient(Map<String, dynamic> changes) async {
    final profile = await _api.updatePatientProfile(changes);
    _applyProfile(profile);
    _syncReminders();
    _notify();
  }

  Map<String, dynamic>? logFor(DateTime day) => _logs[dateKey(day)];

  /// The actual period date to show for [day]: the one saved on that day,
  /// otherwise the latest one entered for the same cycle.
  DateTime? actualPeriodFor(DateTime day) {
    final date = dateOnly(day);
    final own = parseDate(logFor(date)?['actual_period']);
    if (own != null) return own;

    final anchor = _anchorFor(date);
    if (anchor == null) return null;

    DateTime? latest;
    for (final log in _logs.values) {
      final actual = parseDate(log['actual_period']);
      if (actual == null ||
          actual.isBefore(anchor) ||
          actual.isAfter(date) ||
          daysBetween(actual, date) >= cycleLength) {
        continue;
      }
      if (latest == null || actual.isAfter(latest)) latest = actual;
    }
    return latest;
  }

  /// Medications recorded in that day's log only.
  List<Medication> takenOn(DateTime day) =>
      (logFor(day)?['medications_taken'] as List? ?? const [])
          .whereType<Map>()
          .map((m) => Medication.fromJson(Map<String, dynamic>.from(m)))
          .toList();

  /// Medications to show for [day]: those logged on it, plus those whose
  /// start to end period covers it.
  List<Medication> medicationsShownOn(DateTime day) {
    final logged = takenOn(day);
    final names = logged.map((m) => m.name.trim().toLowerCase()).toSet();
    return [
      ...logged,
      ...medicationsFor(day)
          .where((m) => !names.contains(m.name.trim().toLowerCase())),
    ];
  }

  List<MedicationSchedule> medicationSchedulesFor(DateTime day) =>
      medicationsShownOn(day).map((m) => m.toSchedule()).toList();

  /// Latest known period start on or before [day].
  DateTime? _anchorFor(DateTime day) {
    DateTime? anchor;
    for (final start in _periodStarts) {
      if (start.isAfter(day)) break;
      anchor = start;
    }
    return anchor;
  }

  /// 0-based day within the cycle, or null before the first known period.
  int? cycleDayIndex(DateTime day) {
    final anchor = _anchorFor(dateOnly(day));
    if (anchor == null || cycleLength <= 0) return null;
    return daysBetween(anchor, dateOnly(day)) % cycleLength;
  }

  CyclePhase phaseFor(DateTime day) {
    final date = dateOnly(day);
    if (logFor(date)?['period_flow'] != null) return CyclePhase.period;

    final index = cycleDayIndex(date);
    if (index == null) return CyclePhase.none;

    if (index < periodDuration) {
      final isRecorded =
          daysBetween(_anchorFor(date)!, date) < periodDuration;
      return isRecorded ? CyclePhase.period : CyclePhase.predictedPeriod;
    }

    // Calendar estimate: ovulation about 14 days before the next period.
    final ovulation = cycleLength - CycleRules.lutealDays;
    if (index == ovulation) return CyclePhase.ovulation;
    if (index >= ovulation - CycleRules.fertileDaysBeforeOvulation &&
        index <= ovulation + CycleRules.fertileDaysAfterOvulation) {
      return CyclePhase.fertile;
    }
    return CyclePhase.none;
  }

  DateTime? get nextPeriod {
    final anchor = _anchorFor(today);
    if (anchor == null || cycleLength <= 0) return null;
    final cycles = daysBetween(anchor, today) ~/ cycleLength + 1;
    return DateTime(
        anchor.year, anchor.month, anchor.day + cycles * cycleLength);
  }

  DateTime get firstDay => DateTime(today.year - 1, today.month, 1);

  /// End of the month holding the last medication or the following cycle.
  DateTime get lastDay {
    var last = today;
    final following = nextPeriod;
    if (following != null) {
      last = DateTime(
          following.year, following.month, following.day + cycleLength);
    }
    for (final m in medications) {
      if (m.end != null && m.end!.isAfter(last)) last = m.end!;
    }
    return DateTime(last.year, last.month + 1, 0);
  }

  List<String> usualSymptomsFor(DateTime day) {
    final index = cycleDayIndex(day);
    if (index == null) return const [];
    final String? group;
    if (index < periodDuration) {
      group = 'During Menstruation';
    } else if (index >= cycleLength - CycleRules.preMenstrualDays) {
      group = 'Pre-Menstrual';
    } else if (index < periodDuration + CycleRules.postMenstrualDays) {
      group = 'Post-Menstrual';
    } else {
      group = null;
    }
    return usualSymptoms[group] ?? const [];
  }

  /// Medications scheduled for [day], used to mark the medication period.
  List<Medication> medicationsFor(DateTime day) =>
      medications.where((m) => m.isDueOn(dateOnly(day))).toList();

  bool hasSymptoms(DateTime day) {
    final log = logFor(day);
    if (log == null) return false;
    return (log['symptoms'] as List? ?? const []).isNotEmpty ||
        (log['other_symptoms']?.toString() ?? '').isNotEmpty;
  }

  void selectDay(DateTime selected, DateTime focused) {
    selectedDay = dateOnly(selected);
    focusedDay = focused;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    Storage.profileVersion.removeListener(_onProfileChanged);
    super.dispose();
  }
}
