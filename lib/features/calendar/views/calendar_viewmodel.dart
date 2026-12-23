import 'package:flutter/foundation.dart';

// Adjust this path to wherever storage.dart lives in your project.
import 'package:ferti_360/storage/storage.dart';

enum CyclePhase { none, period, predictedPeriod, fertile, ovulation }

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Reads only the yyyy-MM-dd part, so a UTC timestamp never shifts the day.
DateTime? parseDate(dynamic value) {
  final text = value?.toString() ?? '';
  if (text.length < 10) return null;
  final parsed = DateTime.tryParse(text.substring(0, 10));
  return parsed == null ? null : dateOnly(parsed);
}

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
  bool isLoading = true;
  String? errorMessage;

  DateTime? periodStart;
  late int cycleLength;
  late int periodDuration;
  List<Medication> medications = [];
  Map<String, List<String>> usualSymptoms = {};

  final DateTime today = dateOnly(DateTime.now());
  late DateTime selectedDay = today;
  late DateTime focusedDay = today;

  // Logs made in this session.
  final Set<DateTime> _symptomDays = {};
  final Set<DateTime> _bleedingDays = {};
  final Set<DateTime> _confirmedStarts = {};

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
    periodStart = parseDate(p['first_day_of_period']);

    cycleLength = (p['cycle_length'] as num?)?.toInt() ?? 0;
    periodDuration = (p['period_duration'] as num?)?.toInt() ?? 0;

    medications = (p['medications'] as List? ?? const [])
        .whereType<Map>()
        .map((m) => Medication.fromJson(Map<String, dynamic>.from(m)))
        .toList();

    final grouped = p['categorized_symptoms'];
    usualSymptoms = grouped is Map
        ? grouped.map((key, value) => MapEntry(
        key.toString(),
        (value as List? ?? const []).map((s) => s.toString()).toList()))
        : {};

    return periodStart != null && cycleLength > 0 && periodDuration > 0;
  }

  /// Latest known period start on or before [day].
  DateTime? _anchorFor(DateTime day) {
    DateTime? anchor;
    for (final start in [periodStart, ..._confirmedStarts]) {
      if (start == null || start.isAfter(day)) continue;
      if (anchor == null || start.isAfter(anchor)) anchor = start;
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
    if (_bleedingDays.contains(date)) return CyclePhase.period;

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

  /// One cycle before the recorded period.
  DateTime get firstDay {
    final start = periodStart!.isBefore(today) ? periodStart! : today;
    return DateTime(start.year, start.month, start.day - cycleLength);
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

  bool hasSymptoms(DateTime day) => _symptomDays.contains(dateOnly(day));

  bool isPeriodStart(DateTime day) =>
      dateOnly(day) == periodStart || _confirmedStarts.contains(dateOnly(day));

  void selectDay(DateTime selected, DateTime focused) {
    selectedDay = dateOnly(selected);
    focusedDay = focused;
    _notify();
  }

  void applyLogResult(Map<dynamic, dynamic> result) {
    final raw = result['date'];
    if (raw is! DateTime) return;
    final date = dateOnly(raw);

    if ((result['symptoms'] as List? ?? const []).isNotEmpty) {
      _symptomDays.add(date);
    }
    final flow = result['period_flow']?.toString() ?? '';
    if (flow.isNotEmpty) _bleedingDays.add(date);
    if (result['is_period_start'] == true ||
        result['period_start'] == true ||
        result['isPeriodStart'] == true) {
      _confirmedStarts.add(date);
    }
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
