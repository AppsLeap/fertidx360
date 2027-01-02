import 'package:flutter/material.dart';
import 'package:ferti_360/storage/error_rectifier.dart';

/// A simple medication schedule model. Persist this model through your repository
/// when Supabase integration is added.
class MedicationSchedule {
  MedicationSchedule({
    required this.name,
    required this.dosage,
    required this.frequencyType,
    required this.startDate,
    required this.endDate,
    required this.reminderTime,
    this.intervalDays,
    this.weekdays = const [],
  });

  String name;
  String dosage;
  String frequencyType;
  DateTime startDate;
  DateTime endDate;
  TimeOfDay reminderTime;
  int? intervalDays;
  List<int> weekdays;

  MedicationSchedule copy() => MedicationSchedule(
    name: name,
    dosage: dosage,
    frequencyType: frequencyType,
    startDate: startDate,
    endDate: endDate,
    reminderTime: reminderTime,
    intervalDays: intervalDays,
    weekdays: List<int>.from(weekdays),
  );

  /// Backend representation used by the create/update patient API.
  Map<String, dynamic> toJson() => {
    'name': name,
    'dosage': dosage,
    'frequencyType': frequencyType,
    'startDate': formatIsoDate(startDate),
    'endDate': formatIsoDate(endDate),
    'reminderTime': formatReminderTime(reminderTime),
    if (intervalDays != null) 'intervalDays': intervalDays,
    if (weekdays.isNotEmpty) 'weekdays': weekdays,
  };
}

/// yyyy-MM-dd
String formatIsoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';

/// 24-hour HH:mm
String formatReminderTime(TimeOfDay time) =>
    '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}';

// ---------------------------------------------------------------------------
// Medication list view model
// ---------------------------------------------------------------------------

class MedicationViewModel extends ChangeNotifier {
  MedicationViewModel({List<MedicationSchedule> initialMedications = const []}) {
    _medications.addAll(initialMedications.map((m) => m.copy()));
  }

  final List<MedicationSchedule> _medications = [];

  List<MedicationSchedule> get medications => List.unmodifiable(_medications);

  bool get isEmpty => _medications.isEmpty;

  int get count => _medications.length;

  /// Adds a new medication when [index] is null, otherwise replaces the one at [index].
  void saveMedication(MedicationSchedule medication, {int? index}) {
    if (index == null) {
      _medications.add(medication);
    } else {
      _medications[index] = medication;
    }
    notifyListeners();
  }

  void removeMedication(int index) {
    _medications.removeAt(index);
    notifyListeners();
  }

  /// The list returned to the previous screen when the user finishes.
  List<MedicationSchedule> get result =>
      List<MedicationSchedule>.from(_medications);
}

// ---------------------------------------------------------------------------
// Medication editor view model
// ---------------------------------------------------------------------------

class MedicationEditorViewModel extends ChangeNotifier {
  MedicationEditorViewModel({MedicationSchedule? medication})
      : isEditing = medication != null {
    final m = medication;
    nameController = TextEditingController(text: m?.name ?? '');
    dosageController = TextEditingController(text: m?.dosage ?? '');
    durationController = TextEditingController(
      text: '${(m?.endDate.difference(m.startDate).inDays ?? 30) + 1}',
    );
    _frequency = m?.frequencyType ?? 'Every day';
    _startDate = m?.startDate ?? DateTime.now();
    _endDate = m?.endDate ?? DateTime.now().add(const Duration(days: 30));
    _reminderTime = m?.reminderTime ?? const TimeOfDay(hour: 8, minute: 0);
    _interval = m?.intervalDays ?? 2;
    _weekdays.addAll(m?.weekdays ?? []);
    errors.addListener(notifyListeners);
  }

  static const List<String> frequencyOptions = [
    'Every day',
    'Every 2 days',
    'Every 3 days',
    'Every 4 days',
    'Twice a week',
    'Weekly',
    'Specific weekdays',
    'Custom interval',
  ];

  static const List<String> weekdayNames = [
    'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'
  ];

  final bool isEditing;
  final ErrorRectifier errors = ErrorRectifier();

  late final TextEditingController nameController;
  late final TextEditingController dosageController;
  late final TextEditingController durationController;

  late String _frequency;
  late DateTime _startDate;
  late DateTime _endDate;
  late TimeOfDay _reminderTime;
  int _interval = 2;
  final Set<int> _weekdays = {};

  // ----- Getters -----

  String get frequency => _frequency;
  DateTime get startDate => _startDate;
  DateTime get endDate => _endDate;
  TimeOfDay get reminderTime => _reminderTime;
  int get interval => _interval;
  Set<int> get weekdays => Set.unmodifiable(_weekdays);

  bool get requiresWeekdays =>
      _frequency == 'Twice a week' ||
          _frequency == 'Specific weekdays' ||
          _frequency == 'Weekly';

  bool get isCustomInterval => _frequency == 'Custom interval';

  bool isWeekdaySelected(int weekday) => _weekdays.contains(weekday);

  /// Live preview of the schedule currently being edited.
  MedicationSchedule get previewSchedule => _buildSchedule(forSave: false);

  // ----- Mutations -----

  void setFrequency(String value) {
    errors.clear();
    _frequency = value;

    if (_frequency == 'Weekly' && _weekdays.length > 1) {
      final first = _weekdays.first;
      _weekdays
        ..clear()
        ..add(first);
    }

    if (_frequency == 'Twice a week' && _weekdays.length > 2) {
      final keep = {_weekdays.first, _weekdays.last};
      _weekdays.removeWhere((d) => !keep.contains(d));
    }
    notifyListeners();
  }

  void setInterval(int? value) {
    _interval = value ?? 2;
    notifyListeners();
  }

  void toggleWeekday(int weekday, bool selected) {
    errors.clear();
    if (_frequency == 'Weekly') {
      _weekdays.clear();
    }

    if (selected) {
      if (_frequency != 'Twice a week' || _weekdays.length < 2) {
        _weekdays.add(weekday);
      }
    } else {
      _weekdays.remove(weekday);
    }
    notifyListeners();
  }

  void setStartDate(DateTime date) {
    _startDate = date;
    final duration = int.tryParse(durationController.text) ?? 1;
    _endDate = _startDate.add(Duration(days: duration - 1));
    notifyListeners();
  }

  void setEndDate(DateTime date) {
    errors.clear('duration');
    _endDate = date;
    durationController.text = '${_endDate.difference(_startDate).inDays + 1}';
    notifyListeners();
  }

  void setReminderTime(TimeOfDay time) {
    _reminderTime = time;
    notifyListeners();
  }

  void onDurationChanged(String value) {
    final days = int.tryParse(value.trim());
    if (days != null && days > 0) {
      _endDate = _startDate.add(Duration(days: days - 1));
      notifyListeners();
    }
  }

  // ----- Validation -----

  String? validateName(String? value) =>
      value == null || value.trim().isEmpty ? 'Enter the medication name' : null;

  String? validateDosage(String? value) =>
      value == null || value.trim().isEmpty ? 'Enter the dosage' : null;

  String? validateDuration(String? value) {
    final days = int.tryParse(value?.trim() ?? '');
    return days == null || days < 1
        ? 'Enter a duration of at least 1 day'
        : null;
  }

  /// Validates all fields and schedule rules, and records the errors.
  /// Also recalculates the end date from the duration.
  /// Returns the first error message, or null when the schedule is valid.
  String? validateSchedule() {
    final fields = {
      'name': validateName(nameController.text),
      'dosage': validateDosage(dosageController.text),
      'duration': validateDuration(durationController.text),
    };
    if (!errors.validate(fields)) {
      return fields.values.firstWhere((message) => message != null);
    }

    final duration = int.parse(durationController.text.trim());
    _endDate = _startDate.add(Duration(days: duration - 1));

    if (requiresWeekdays && _weekdays.isEmpty) {
      const message = 'Please select at least one weekday.';
      errors.showMessage(message);
      return message;
    }
    return null;
  }

  /// Builds the final schedule. Call after [validateSchedule] succeeds.
  MedicationSchedule buildSchedule() => _buildSchedule(forSave: true);

  // ----- Internals -----

  int? get _intervalDays {
    switch (_frequency) {
      case 'Custom interval':
        return _interval;
      case 'Every 2 days':
        return 2;
      case 'Every 3 days':
        return 3;
      case 'Every 4 days':
        return 4;
      case 'Every day':
        return 1;
      default:
        return null;
    }
  }

  MedicationSchedule _buildSchedule({required bool forSave}) {
    final List<int> weekdays;
    if (forSave) {
      weekdays = requiresWeekdays ? (_weekdays.toList()..sort()) : [];
    } else {
      weekdays = _weekdays.toList();
    }

    return MedicationSchedule(
      name: forSave ? nameController.text.trim() : nameController.text,
      dosage: forSave ? dosageController.text.trim() : dosageController.text,
      frequencyType: _frequency,
      startDate: _startDate,
      endDate: _endDate,
      reminderTime: _reminderTime,
      intervalDays: _intervalDays,
      weekdays: weekdays,
    );
  }

  @override
  void dispose() {
    errors.dispose();
    nameController.dispose();
    dosageController.dispose();
    durationController.dispose();
    super.dispose();
  }
}

// ---------------------------------------------------------------------------
// Shared schedule / formatting helpers
// ---------------------------------------------------------------------------

String frequencyLabel(MedicationSchedule m) {
  if (m.frequencyType == 'Twice a week' ||
      m.frequencyType == 'Specific weekdays' ||
      m.frequencyType == 'Weekly') {
    return '${m.frequencyType}: ${m.weekdays.map(weekdayName).join(', ')}';
  }
  if (m.frequencyType == 'Custom interval') {
    return 'Every ${m.intervalDays} days';
  }
  return m.frequencyType;
}

String previewDates(MedicationSchedule m) {
  final all = generateDates(m);
  final dates = all.take(6).toList();
  if (dates.isEmpty) return 'Select a frequency and date range to preview.';
  final formatted = dates.map(formatDate).join(' • ');
  return dates.length == 6 && all.length > 6 ? '$formatted • …' : formatted;
}

List<DateTime> generateDates(MedicationSchedule m) {
  final result = <DateTime>[];
  final start = DateTime(m.startDate.year, m.startDate.month, m.startDate.day);
  final end = DateTime(m.endDate.year, m.endDate.month, m.endDate.day);
  if (end.isBefore(start)) return result;

  if (m.frequencyType == 'Every day' ||
      m.frequencyType == 'Every 2 days' ||
      m.frequencyType == 'Every 3 days' ||
      m.frequencyType == 'Every 4 days' ||
      m.frequencyType == 'Custom interval') {
    final interval = m.intervalDays ??
        (m.frequencyType == 'Every day'
            ? 1
            : m.frequencyType == 'Every 2 days'
            ? 2
            : m.frequencyType == 'Every 3 days'
            ? 3
            : m.frequencyType == 'Every 4 days'
            ? 4
            : 1);
    for (var date = start;
    !date.isAfter(end) && result.length < 1000;
    date = date.add(Duration(days: interval))) {
      result.add(date);
    }
  } else {
    final days = m.weekdays.toSet();
    for (var date = start;
    !date.isAfter(end) && result.length < 1000;
    date = date.add(const Duration(days: 1))) {
      if (days.contains(date.weekday)) result.add(date);
    }
  }
  return result;
}

String weekdayName(int weekday) =>
    const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][weekday - 1];

String formatDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')} ${monthName(date.month)} ${date.year}';

String monthName(int month) => const [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
][month - 1];
