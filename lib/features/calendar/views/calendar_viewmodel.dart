import 'package:flutter/foundation.dart';

// Adjust these paths to match your project.
import 'package:ferti_360/storage/storage.dart';
import 'package:ferti_360/features/onboarding/views/onboarding_api_service.dart';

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
    return frequency.toLowerCase().contains('daily');
  }
}

class CalendarViewModel extends ChangeNotifier {
  CalendarViewModel({OnboardingApiService? api})
      : _api = api ?? OnboardingApiService();

  final OnboardingApiService _api;

  bool isLoading = true;
  String? errorMessage;

  int cycleLength = 0;
  int periodDuration = 0;
  List<Medication> medications = [];
  Map<String, List<String>> usualSymptoms = {};

  final DateTime today = dateOnly(DateTime.now());
  late DateTime selectedDay = today;
  late DateTime focusedDay = today;

  /// The period date given at onboarding.
  DateTime? _baselineStart;

  /// Saved daily logs, keyed by yyyy-MM-dd.
  Map<String, Map<String, dynamic>> _logs = {};

  /// Every known period start, oldest first.
  List<DateTime> _periodStarts = [];

  bool _disposed = false;

  Future<void> load() async {
    isLoading = true;
    errorMessage = null;
    _notify();

    try {
      final stored = await Storage.getProfileData();
      if (stored == null) {
        errorMessage = 'No profile found. Please sign in again.';
      } else {
        // Works with the full API response or only its "data" object.
        final nested = stored['data'];
        final complete = _applyProfile({
          if (nested is Map) ...Map<String, dynamic>.from(nested),
          ...stored,
        });
        if (!complete) {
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

  /// Returns false if a value needed for the calendar is missing.
  bool _applyProfile(Map<String, dynamic> p) {
    _baselineStart = parseDate(
        p['onboarding_period_start'] ?? p['first_day_of_period']);

    // The user's average cycle length, as stored in their profile.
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

    final logs = p['daily_logs'];
    _logs = {
      if (logs is Map)
        for (final e in logs.entries)
          if (e.value is Map)
            e.key.toString(): Map<String, dynamic>.from(e.value as Map),
    };

    _periodStarts = _startsFrom(_logs);

    return _periodStarts.isNotEmpty && cycleLength > 0 && periodDuration > 0;
  }

  /// Works out period starts from the onboarding date and logged flow.
  /// Any logged flow, including spotting, can start a period.
  List<DateTime> _startsFrom(Map<String, Map<String, dynamic>> logs) {
    final bleeding = <DateTime>[
      if (_baselineStart != null) _baselineStart!,
      for (final e in logs.entries)
        if (e.value['period_flow'] != null &&
            parseDate(e.key) != null)
          parseDate(e.key)!,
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

  /// Sends one day's log to the server, then refreshes the calendar.
  /// Throws if the update fails, leaving the calendar unchanged.
  Future<void> saveLog(Map<String, dynamic> result) async {
    final date = dateOnly(result['date'] as DateTime);
    final entry = Map<String, dynamic>.from(result)..remove('date');
    final isEmpty = entry.values.every((v) =>
    v == null || v == false || v == '' || (v is List && v.isEmpty));

    final logs = Map<String, Map<String, dynamic>>.from(_logs);
    if (isEmpty) {
      logs.remove(dateKey(date));
    } else {
      logs[dateKey(date)] = entry;
    }
    final starts = _startsFrom(logs);

    final profile = await _api.updatePatientProfile({
      'daily_logs': logs,
      if (_baselineStart != null)
        'onboarding_period_start': dateKey(_baselineStart!),
      if (starts.isNotEmpty) 'first_day_of_period': dateKey(starts.last),
    });

    _applyProfile(profile);
    _notify();
  }

  Map<String, dynamic>? logFor(DateTime day) => _logs[dateKey(day)];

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
    if (anchor == null) return null;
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
    if (anchor == null) return null;
    final cycles = daysBetween(anchor, today) ~/ cycleLength + 1;
    return DateTime(
        anchor.year, anchor.month, anchor.day + cycles * cycleLength);
  }

  /// One cycle before the earliest period or log.
  DateTime get firstDay {
    var first = today;
    for (final d in [..._periodStarts, ..._logs.keys.map(parseDate)]) {
      if (d != null && d.isBefore(first)) first = d;
    }
    return DateTime(first.year, first.month, first.day - cycleLength);
  }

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
    super.dispose();
  }
}
