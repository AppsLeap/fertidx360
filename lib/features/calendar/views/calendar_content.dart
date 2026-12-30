import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';

import 'package:ferti_360/core/constants/app_colors.dart';
import '../widgets/daily_log_modal_view.dart';
import 'calendar_viewmodel.dart';

const _medicationColor = Colors.deepPurple;

class CalendarContent extends StatefulWidget {
  const CalendarContent({super.key});

  @override
  State<CalendarContent> createState() => _CalendarContentState();
}

class _CalendarContentState extends State<CalendarContent> {
  final CalendarViewModel _vm = CalendarViewModel();

  @override
  void initState() {
    super.initState();
    _vm.load();
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  Future<void> _openDailyLog() async {
    final day = _vm.selectedDay;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (_) => DailyLogModalView(
        selectedDate: day,
        initialLog: _vm.logFor(day),
        savedActualPeriodDate: parseDate(_vm.logFor(day)?['actual_period']),
        predictedPeriodDate: _vm.nextPeriod,
        initialMedications: _vm.medicationSchedules,
        initialCategorizedSymptoms: _vm.usualSymptoms,
        onSave: _vm.saveLog,
        onUpdatePatient: (changes) => _vm.updateFromDailyLog(day, changes),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) {
        if (_vm.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }
        if (_vm.errorMessage != null) return _message();

        return ColoredBox(
          color: AppColors.calendarBackground,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              ColoredBox(
                color: AppColors.white,
                child: Column(
                  children: [_summary(), _calendar(), _legend()],
                ),
              ),
              if (_vm.logsError != null)
                TextButton(
                  onPressed: _vm.load,
                  child: Text('${_vm.logsError} Tap to retry.'),
                ),
              _dayDetails(),
            ],
          ),
        );
      },
    );
  }

  Widget _message() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_vm.errorMessage!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: _vm.load, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }

  String _shortDate(DateTime d) =>
      MaterialLocalizations.of(context).formatShortMonthDay(d);

  Widget _text(String value,
      {double size = 13, FontWeight? weight, Color? color}) {
    return Text(
      value,
      style: TextStyle(
        fontSize: size,
        fontWeight: weight,
        color: color ?? AppColors.textColor,
      ),
    );
  }

  Widget _summary() {
    final index = _vm.cycleDayIndex(_vm.today);
    final next = _vm.nextPeriod;
    final inPeriod = _vm.phaseFor(_vm.today) == CyclePhase.period;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _text(
            index == null
                ? 'Your cycle'
                : 'Day ${index + 1} of your ${_vm.cycleLength}-day cycle',
            size: 20,
            weight: FontWeight.w700,
          ),
          if (inPeriod)
            _text('You are on your period', weight: FontWeight.w600),
          if (next != null)
            _text('Next period expected around ${_shortDate(next)}',
                color: AppColors.secondaryTextColor),
        ],
      ),
    );
  }

  Widget _calendar() {
    final weekday = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: AppColors.secondaryTextColor,
    );
    return TableCalendar(
      firstDay: _vm.firstDay,
      lastDay: _vm.lastDay,
      focusedDay: _vm.focusedDay,
      rowHeight: 50,
      availableGestures: AvailableGestures.horizontalSwipe,
      selectedDayPredicate: (day) => isSameDay(_vm.selectedDay, day),
      onDaySelected: _vm.selectDay,
      onPageChanged: (day) => _vm.focusedDay = day,
      calendarStyle: const CalendarStyle(outsideDaysVisible: false),
      headerStyle: HeaderStyle(
        formatButtonVisible: false,
        titleCentered: true,
        titleTextStyle: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: AppColors.textColor,
        ),
      ),
      daysOfWeekStyle:
      DaysOfWeekStyle(weekdayStyle: weekday, weekendStyle: weekday),
      calendarBuilders: CalendarBuilders(
        defaultBuilder: (_, day, __) => _dayCell(day),
        todayBuilder: (_, day, __) => _dayCell(day),
        selectedBuilder: (_, day, __) => _dayCell(day),
      ),
    );
  }

  Widget _dayCell(DateTime day) {
    final phase = _vm.phaseFor(day);
    final selected = isSameDay(day, _vm.selectedDay);
    final isToday = isSameDay(day, _vm.today);

    final Color fill = switch (phase) {
      CyclePhase.period => AppColors.periodColor,
      CyclePhase.fertile => AppColors.fertileColor,
      CyclePhase.ovulation => AppColors.ovulationColor,
      _ => Colors.transparent,
    };

    Border? border;
    if (selected) {
      border = Border.all(color: AppColors.primaryTeal, width: 2);
    } else if (phase == CyclePhase.predictedPeriod) {
      border = Border.all(color: AppColors.periodColor, width: 1.5);
    } else if (isToday) {
      border = Border.all(color: AppColors.secondaryTextColor, width: 1);
    }

    return Container(
      margin: const EdgeInsets.all(3),
      decoration:
      BoxDecoration(shape: BoxShape.circle, color: fill, border: border),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _text('${day.day}',
              weight: isToday ? FontWeight.w800 : FontWeight.w500),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Solid: logged that day. Light: medication period.
              if (_vm.takenOn(day).isNotEmpty)
                const Icon(Icons.medication, size: 11, color: _medicationColor)
              else if (_vm.medicationsFor(day).isNotEmpty)
                Icon(Icons.medication,
                    size: 11, color: _medicationColor.shade200),
              if (_vm.hasSymptoms(day))
                Icon(Icons.circle, size: 7, color: AppColors.symptomsColor),
            ],
          ),
        ],
      ),
    );
  }

  Widget _legendItem(IconData icon, Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 4),
        _text(label, size: 11),
      ],
    );
  }

  Widget _legend() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
      child: Wrap(
        spacing: 14,
        runSpacing: 8,
        children: [
          _legendItem(Icons.circle, AppColors.periodColor, 'Period'),
          _legendItem(Icons.circle_outlined, AppColors.periodColor,
              'Predicted period'),
          _legendItem(Icons.circle, AppColors.fertileColor, 'Fertile window'),
          _legendItem(Icons.circle, AppColors.ovulationColor, 'Ovulation'),
          _legendItem(
              Icons.circle, AppColors.symptomsColor, 'Symptoms logged'),
          _legendItem(
              Icons.medication, _medicationColor, 'Medication logged'),
          _legendItem(Icons.medication, _medicationColor.shade200,
              'Medication period'),
        ],
      ),
    );
  }

  List<Widget> _loggedDetails(Map<String, dynamic> log) {
    String value(String key) => log[key]?.toString() ?? '';
    final symptoms = (log['symptoms'] as List? ?? const []).join(', ');
    final actual = parseDate(log['actual_period']);
    final lines = [
      if (actual != null) 'Actual period date: ${_shortDate(actual)}',
      if (value('period_flow').isNotEmpty)
        'Period flow: ${value('period_flow')}',
      if (value('ovulation_result').isNotEmpty)
        'Ovulation test: ${value('ovulation_result')}',
      if (symptoms.isNotEmpty) 'Symptoms: $symptoms',
      if (value('other_symptoms').isNotEmpty)
        'Notes: ${value('other_symptoms')}',
      if (value('mood').isNotEmpty) 'Mood: ${value('mood')}',
      if (value('sleep').isNotEmpty) 'Sleep: ${value('sleep')} hours',
      if (value('weight').isNotEmpty) 'Weight: ${value('weight')} lbs',
    ];
    return [
      const SizedBox(height: 8),
      _text('Your log', weight: FontWeight.w600),
      for (final line in lines) _text(line),
    ];
  }

  Widget _dayDetails() {
    final day = _vm.selectedDay;
    final index = _vm.cycleDayIndex(day);
    final medications = _vm.takenOn(day);
    final symptoms = _vm.usualSymptomsFor(day);
    final log = _vm.logFor(day);
    final phase = switch (_vm.phaseFor(day)) {
      CyclePhase.period => 'Period',
      CyclePhase.predictedPeriod => 'Predicted period',
      CyclePhase.fertile => 'Estimated fertile window',
      CyclePhase.ovulation => 'Estimated ovulation',
      CyclePhase.none => null,
    };

    return Card(
      margin: const EdgeInsets.all(16),
      color: AppColors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _text(_shortDate(day), size: 17, weight: FontWeight.w700),
            _text(
              [
                if (index != null) 'Cycle day ${index + 1}',
                if (phase != null) phase,
              ].join(', '),
              color: AppColors.secondaryTextColor,
            ),
            if (log != null) ..._loggedDetails(log),
            const SizedBox(height: 8),
            if (medications.isEmpty)
              _text('No medication logged.')
            else
              for (final m in medications)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading:
                  const Icon(Icons.medication, color: _medicationColor),
                  title: _text(m.name, size: 14, weight: FontWeight.w600),
                  subtitle: _text(
                    'Dose: ${m.dosage}, at ${m.reminderTime}\n${m.frequency}',
                    color: AppColors.secondaryTextColor,
                  ),
                ),
            if (symptoms.isNotEmpty) ...[
              const SizedBox(height: 8),
              _text('Symptoms you usually have around now',
                  weight: FontWeight.w600),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                children: [for (final s in symptoms) Chip(label: Text(s))],
              ),
            ],
            const SizedBox(height: 12),
            FilledButton(
              onPressed: day.isAfter(_vm.today) || log?['is_locked'] == true
                  ? null
                  : _openDailyLog,
              child: Text(log == null ? 'Log this day' : 'Edit log'),
            ),
          ],
        ),
      ),
    );
  }
}
