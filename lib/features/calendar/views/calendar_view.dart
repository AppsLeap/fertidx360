import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';

import 'package:ferti_360/core/constants/app_colors.dart';
import '../widgets/daily_log_modal_view.dart';

/// Data supplied to the calendar. Optional collections preserve compatibility
/// with existing call sites.
class CalendarContent extends StatefulWidget {
  final DateTime firstDayOfPeriod;
  final int cycleLength;
  final Set<DateTime> symptomsLoggedDays;
  final Set<DateTime> actualBleedingDays;
  final Set<DateTime> confirmedPeriodStartDays;
  final Set<DateTime> predictedPeriodDays;

  const CalendarContent({
    super.key,
    required this.firstDayOfPeriod,
    required this.cycleLength,
    this.symptomsLoggedDays = const {},
    this.actualBleedingDays = const {},
    this.confirmedPeriodStartDays = const {},
    this.predictedPeriodDays = const {},
  });

  @override
  State<CalendarContent> createState() => _CalendarContentState();
}

/// SRP: owns view state and coordinates the calendar, date service and log modal.
class _CalendarContentState extends State<CalendarContent> {
  late DateTime _focusedDay;
  DateTime? _selectedDay;
  late CalendarDateData _dateData;

  CalendarFormat _calendarFormat = CalendarFormat.month;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _initializeState();
  }

  void _initializeState() {
    final today = CalendarDateService.normalize(DateTime.now());
    _focusedDay = today;
    _selectedDay = today;
    _dateData = CalendarDateData.fromWidget(widget);
  }

  @override
  void didUpdateWidget(covariant CalendarContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_hasDateDataChanged(oldWidget)) {
      _dateData = CalendarDateData.fromWidget(widget);
    }
  }

  bool _hasDateDataChanged(CalendarContent oldWidget) {
    return oldWidget.firstDayOfPeriod != widget.firstDayOfPeriod ||
        oldWidget.cycleLength != widget.cycleLength ||
        oldWidget.symptomsLoggedDays != widget.symptomsLoggedDays ||
        oldWidget.actualBleedingDays != widget.actualBleedingDays ||
        oldWidget.confirmedPeriodStartDays != widget.confirmedPeriodStartDays ||
        oldWidget.predictedPeriodDays != widget.predictedPeriodDays;
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _selectDay(DateTime selectedDay, DateTime focusedDay) {
    setState(() {
      _selectedDay = selectedDay;
      _focusedDay = focusedDay;
    });
    _openDailyLog(selectedDay);
  }

  void _changeFormat(CalendarFormat format) {
    setState(() => _calendarFormat = format);
  }

  void _updateFocusedDay(DateTime day) {
    _focusedDay = day;
  }

  Future<void> _openDailyLog(DateTime selectedDay) async {
    final result = await DailyLogDialog.show(context, selectedDay);
    if (!mounted || result == null) return;

    final updatedData = _dateData.applyLogResult(result);
    if (updatedData != _dateData) {
      setState(() => _dateData = updatedData);
    }
  }

  DateTime _firstVisibleDay() => CalendarDateService.firstVisibleDay();
  DateTime _lastVisibleDay() => CalendarDateService.lastVisibleDay();

  @override
  Widget build(BuildContext context) {
    return Scrollbar(
      controller: _scrollController,
      thumbVisibility: false,
      thickness: 4,
      radius: const Radius.circular(2),
      child: SingleChildScrollView(
        controller: _scrollController,
        child: ColoredBox(
          color: AppColors.calendarBackground,
          child: Column(
            children: [
              ColoredBox(
                color: AppColors.white,
                child: _buildTableCalendar(),
              ),
              ColoredBox(
                color: AppColors.white,
                child: CalendarLegend(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTableCalendar() {
    return TableCalendar(
      firstDay: _firstVisibleDay(),
      lastDay: _lastVisibleDay(),
      focusedDay: _focusedDay,
      calendarFormat: _calendarFormat,
      selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
      onDaySelected: _selectDay,
      onFormatChanged: _changeFormat,
      onPageChanged: _updateFocusedDay,
      calendarStyle: const CalendarStyle(
        outsideDaysVisible: false,
        defaultDecoration: BoxDecoration(shape: BoxShape.circle, color: Colors.transparent),
        todayDecoration: BoxDecoration(shape: BoxShape.circle, color: Colors.transparent),
        selectedDecoration: BoxDecoration(shape: BoxShape.circle, color: Colors.transparent),
        weekendDecoration: BoxDecoration(shape: BoxShape.circle, color: Colors.transparent),
      ),
      calendarBuilders: CalendarBuilders(
        defaultBuilder: (context, day, focusedDay) =>
            _buildDayCell(day, isToday: isSameDay(day, DateTime.now())),
        todayBuilder: (context, day, focusedDay) => _buildDayCell(day, isToday: true),
        selectedBuilder: (context, day, focusedDay) =>
            _buildDayCell(day, isToday: isSameDay(day, DateTime.now())),
      ),
      headerStyle: HeaderStyle(
        formatButtonVisible: false,
        titleCentered: true,
        titleTextStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: AppColors.textColor,
        ),
        leftChevronIcon: Icon(Icons.chevron_left, color: AppColors.textColor),
        rightChevronIcon: Icon(Icons.chevron_right, color: AppColors.textColor),
      ),
      daysOfWeekStyle: DaysOfWeekStyle(
        weekdayStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.secondaryTextColor),
        weekendStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.secondaryTextColor),
      ),
    );
  }

  Widget _buildDayCell(DateTime day, {required bool isToday}) {
    return CalendarDayCell(
      day: day,
      isToday: isToday,
      isSelected: isSameDay(_selectedDay, day),
      dateData: _dateData,
    );
  }
}

/// Immutable state data, with copy-on-update behavior for log changes.
class CalendarDateData {
  final DateTime periodStart;
  final int cycleLength;
  final Set<DateTime> symptoms;
  final Set<DateTime> actualBleeding;
  final Set<DateTime> confirmedStarts;
  final Set<DateTime> explicitPredictions;

  const CalendarDateData({
    required this.periodStart,
    required this.cycleLength,
    required this.symptoms,
    required this.actualBleeding,
    required this.confirmedStarts,
    required this.explicitPredictions,
  });

  factory CalendarDateData.fromWidget(CalendarContent widget) {
    return CalendarDateData(
      periodStart: CalendarDateService.normalize(widget.firstDayOfPeriod),
      cycleLength: widget.cycleLength,
      symptoms: CalendarDateService.normalizeSet(widget.symptomsLoggedDays),
      actualBleeding: CalendarDateService.normalizeSet(widget.actualBleedingDays),
      confirmedStarts: CalendarDateService.normalizeSet(widget.confirmedPeriodStartDays),
      explicitPredictions: CalendarDateService.normalizeSet(widget.predictedPeriodDays),
    );
  }

  CalendarDateData applyLogResult(Map<dynamic, dynamic> result) {
    if (result['date'] is! DateTime) return this;
    final date = CalendarDateService.normalize(result['date'] as DateTime);
    final nextSymptoms = Set<DateTime>.from(symptoms);
    final nextBleeding = Set<DateTime>.from(actualBleeding);
    final nextStarts = Set<DateTime>.from(confirmedStarts);

    final symptomList = result['symptoms'] as List? ?? const [];
    final flow = result['period_flow']?.toString();
    if (symptomList.isNotEmpty) nextSymptoms.add(date);
    if (flow != null && flow.isNotEmpty) nextBleeding.add(date);
    if (result['is_period_start'] == true ||
        result['period_start'] == true ||
        result['isPeriodStart'] == true) {
      nextStarts.add(date);
    }

    return CalendarDateData(
      periodStart: periodStart,
      cycleLength: cycleLength,
      symptoms: nextSymptoms,
      actualBleeding: nextBleeding,
      confirmedStarts: nextStarts,
      explicitPredictions: explicitPredictions,
    );
  }
}

/// SRP: pure date calculations and date normalization only.
class CalendarDateService {
  static const int periodDuration = 5;
  static const int fertileStart = 10;
  static const int fertileEnd = 18;
  static const int ovulationStart = 13;
  static const int ovulationEnd = 15;
  static const Set<int> medicationDays = {13, 15, 17, 20, 27};

  static DateTime normalize(DateTime date) => DateTime(date.year, date.month, date.day);

  static Set<DateTime> normalizeSet(Set<DateTime> dates) =>
      dates.map(normalize).toSet();

  static bool containsDate(Set<DateTime> dates, DateTime day) =>
      dates.any((date) => isSameDay(date, day));

  static int? cycleDay(DateTime day, DateTime periodStart, int cycleLength) {
    if (cycleLength <= 0) return null;
    final difference = normalize(day).difference(normalize(periodStart)).inDays;
    return ((difference % cycleLength) + cycleLength) % cycleLength;
  }

  static bool isEstimatedPeriodDay(DateTime day, DateTime start, int cycleLength) {
    final value = cycleDay(day, start, cycleLength);
    return value != null && value < periodDuration;
  }

  static bool isPredictedPeriodDay(CalendarDateData data, DateTime day) {
    if (containsDate(data.explicitPredictions, day)) return true;
    if (!normalize(day).isAfter(normalize(data.periodStart))) return false;
    return isEstimatedPeriodDay(day, data.periodStart, data.cycleLength);
  }

  static bool isFertileDay(DateTime day, DateTime start, int cycleLength) {
    final value = cycleDay(day, start, cycleLength);
    return value != null && value >= fertileStart && value < fertileEnd;
  }

  static bool isOvulationDay(DateTime day, DateTime start, int cycleLength) {
    final value = cycleDay(day, start, cycleLength);
    return value != null && value >= ovulationStart && value < ovulationEnd;
  }

  static bool isMedicationDay(DateTime day) => medicationDays.contains(day.day);

  static Color? predictionColor(CalendarDateData data, DateTime day) {
    if (isOvulationDay(day, data.periodStart, data.cycleLength)) {
      return AppColors.ovulationColor;
    }
    if (isFertileDay(day, data.periodStart, data.cycleLength)) {
      return AppColors.fertileColor;
    }
    if (isPredictedPeriodDay(data, day)) return AppColors.periodColor;
    return null;
  }

  static DateTime firstVisibleDay() {
    final now = DateTime.now();
    return DateTime(now.year, now.month - 12, 1);
  }

  static DateTime lastVisibleDay() {
    final now = DateTime.now();
    return DateTime(now.year, now.month + 3, 0);
  }
}

/// SRP: builds the visual representation for a single calendar date.
class CalendarDayCell extends StatelessWidget {
  final DateTime day;
  final bool isToday;
  final bool isSelected;
  final CalendarDateData dateData;

  const CalendarDayCell({
    super.key,
    required this.day,
    required this.isToday,
    required this.isSelected,
    required this.dateData,
  });

  bool get _hasSymptoms => CalendarDateService.containsDate(dateData.symptoms, day);
  bool get _hasBleeding => CalendarDateService.containsDate(dateData.actualBleeding, day);
  bool get _isActualStart =>
      CalendarDateService.containsDate(dateData.confirmedStarts, day) ||
          isSameDay(day, dateData.periodStart);
  bool get _isPredicted =>
      CalendarDateService.isPredictedPeriodDay(dateData, day);
  bool get _isMedication => CalendarDateService.isMedicationDay(day);
  Color? get _predictionColor => CalendarDateService.predictionColor(dateData, day);

  Color get _fillColor =>
      _hasBleeding ? AppColors.periodColor : (_predictionColor ?? Colors.transparent);

  Border? get _border {
    if (isToday || isSelected) return Border.all(color: AppColors.ovulationColor, width: 1.8);
    if (_isPredicted && !_hasBleeding) return Border.all(color: AppColors.periodColor, width: 1.5);
    return null;
  }

  Widget _buildCircle() {
    return Container(
      margin: const EdgeInsets.all(3),
      decoration: BoxDecoration(shape: BoxShape.circle, color: _fillColor, border: _border),
    );
  }

  Widget _buildSymptomMarker() {
    if (!_hasSymptoms) return const SizedBox.shrink();
    return Positioned(
      bottom: 3,
      left: 4,
      child: Container(
        width: 6,
        height: 6,
        decoration: BoxDecoration(
          color: AppColors.symptomsColor,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 0.5),
        ),
      ),
    );
  }

  Widget _buildActualStartMarker() {
    if (!_isActualStart) return const SizedBox.shrink();
    return const Positioned(
      top: 2,
      right: 3,
      child: SizedBox(
        width: 5,
        height: 5,
        child: DecoratedBox(decoration: BoxDecoration(color: Colors.black, shape: BoxShape.circle)),
      ),
    );
  }

  Widget _buildMedicationMarker() {
    if (!_isMedication) return const SizedBox(height: 4);
    return const Padding(
      padding: EdgeInsets.only(top: 1),
      child: Icon(Icons.medication, size: 12, color: Colors.deepPurple),
    );
  }

  Widget _buildDateLabel() {
    return Text(
      '${day.day}',
      style: TextStyle(
        color: AppColors.textColor,
        fontWeight: isSelected || isToday ? FontWeight.w600 : FontWeight.w500,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        _buildCircle(),
        _buildSymptomMarker(),
        _buildActualStartMarker(),
        Column(mainAxisAlignment: MainAxisAlignment.center, children: [_buildDateLabel(), _buildMedicationMarker()]),
      ],
    );
  }
}

/// SRP: legend layout and its reusable legend item.
class CalendarLegend extends StatelessWidget {
  const CalendarLegend({super.key});

  Widget _item({
    required Color color,
    required String label,
    bool outlined = false,
    bool marker = false,
  }) {
    final swatch = Container(
      width: marker ? 14 : 16,
      height: marker ? 5 : 16,
      decoration: BoxDecoration(
        color: outlined ? Colors.transparent : color,
        shape: marker ? BoxShape.rectangle : BoxShape.circle,
        borderRadius: marker ? BorderRadius.circular(2) : null,
        border: outlined ? Border.all(color: color, width: 1.5) : null,
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          swatch,
          const SizedBox(width: 6),
          Text(label, style: TextStyle(fontSize: 11, color: AppColors.textColor)),
        ],
      ),
    );
  }

  Widget _medicationLegendItem() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.medication, size: 14, color: Colors.deepPurple),
          const SizedBox(width: 6),
          Text('Medication day', style: TextStyle(fontSize: 11, color: AppColors.textColor)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
      child: Wrap(
        alignment: WrapAlignment.start,
        spacing: 8,
        runSpacing: 4,
        children: [
          _item(color: AppColors.periodColor, label: 'Actual bleeding'),
          _item(color: AppColors.fertileColor, label: 'Fertile window'),
          _item(color: AppColors.ovulationColor, label: 'Ovulation'),
          _item(color: AppColors.symptomsColor, label: 'Symptoms logged', marker: true),
          _item(color: AppColors.periodColor, label: 'Predicted period', outlined: true),
          _item(color: Colors.black, label: 'Actual period start', marker: true),
          _medicationLegendItem(),
        ],
      ),
    );
  }
}

/// SRP: handles presenting the daily log bottom sheet.
class DailyLogDialog {
  static Future<Map<dynamic, dynamic>?> show(
      BuildContext context,
      DateTime selectedDate,
      ) async {
    final result = await showModalBottomSheet<dynamic>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DailyLogModalView(selectedDate: selectedDate),
    );
    if (result is Map) return Map<dynamic, dynamic>.from(result);
    return null;
  }
}
