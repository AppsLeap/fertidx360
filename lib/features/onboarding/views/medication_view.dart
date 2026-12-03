
import 'package:flutter/material.dart';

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
}

class MedicationView extends StatefulWidget {
  const MedicationView({super.key, this.initialMedications = const []});

  final List<MedicationSchedule> initialMedications;

  @override
  State<MedicationView> createState() => _MedicationViewState();
}

class _MedicationViewState extends State<MedicationView> {
  static const Color _teal = Color(0xFF5DADA4);
  final List<MedicationSchedule> _medications = [];

  @override
  void initState() {
    super.initState();
    _medications.addAll(widget.initialMedications.map((m) => m.copy()));
  }

  Future<void> _openEditor({MedicationSchedule? existing, int? index}) async {
    final result = await Navigator.push<MedicationSchedule>(
      context,
      MaterialPageRoute(
        builder: (_) => MedicationEditorView(medication: existing?.copy()),
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      if (index == null) {
        _medications.add(result);
      } else {
        _medications[index] = result;
      }
    });
  }

  void _removeMedication(int index) {
    setState(() => _medications.removeAt(index));
  }

  void _finish() => Navigator.pop(context, List<MedicationSchedule>.from(_medications));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F0),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF5F5F0),
        elevation: 0,
        foregroundColor: const Color(0xFF2D2D2D),
        title: const Text('Medication Schedule'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                children: [
                  const Text('Manage your medications', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: Color(0xFF2D2D2D))),
                  const SizedBox(height: 8),
                  const Text('Add medication details once. Your schedule dates and reminders will be calculated automatically.', style: TextStyle(color: Color(0xFF737373), height: 1.4)),
                  const SizedBox(height: 20),
                  if (_medications.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
                      child: const Column(children: [
                        Icon(Icons.medication_outlined, size: 42, color: _teal),
                        SizedBox(height: 12),
                        Text('No medications added', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                        SizedBox(height: 6),
                        Text('Add a medication to configure its dosage, schedule and reminder.', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF737373))),
                      ]),
                    ),
                  ...List.generate(_medications.length, (i) => _MedicationCard(
                    medication: _medications[i],
                    onEdit: () => _openEditor(existing: _medications[i], index: i),
                    onDelete: () => _removeMedication(i),
                  )),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => _openEditor(),
                    icon: const Icon(Icons.add_circle_outline),
                    label: const Text('Add Another Medication'),
                    style: OutlinedButton.styleFrom(foregroundColor: _teal, side: const BorderSide(color: _teal), padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  ),
                  const SizedBox(height: 12),
                  const Text('Medication schedules should follow the instructions provided by your healthcare professional.', style: TextStyle(fontSize: 12, color: Color(0xFF777777)), textAlign: TextAlign.center),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: SizedBox(width: double.infinity, child: ElevatedButton(
                onPressed: _finish,
                style: ElevatedButton.styleFrom(backgroundColor: _teal, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), elevation: 0),
                child: const Text('Save Medication Details', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
              )),
            ),
          ],
        ),
      ),
    );
  }
}

class _MedicationCard extends StatelessWidget {
  const _MedicationCard({required this.medication, required this.onEdit, required this.onDelete});
  final MedicationSchedule medication;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const CircleAvatar(backgroundColor: Color(0xFFE5F3F0), child: Icon(Icons.medication, color: _MedicationViewState._teal)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(medication.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)), Text(medication.dosage, style: const TextStyle(color: Color(0xFF777777)))])),
            IconButton(tooltip: 'Edit', onPressed: onEdit, icon: const Icon(Icons.edit_outlined, color: _MedicationViewState._teal)),
            IconButton(tooltip: 'Delete', onPressed: onDelete, icon: const Icon(Icons.delete_outline, color: Colors.redAccent)),
          ]),
          const SizedBox(height: 12),
          _info(Icons.repeat, _frequencyLabel(medication)),
          _info(Icons.calendar_today_outlined, '${_date(medication.startDate)} – ${_date(medication.endDate)}'),
          _info(Icons.alarm_outlined, medication.reminderTime.format(context)),
          const SizedBox(height: 8),
          const Text('Upcoming dates', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(_previewDates(medication), style: const TextStyle(color: Color(0xFF5DADA4), height: 1.4)),
        ]),
      ),
    );
  }

  Widget _info(IconData icon, String value) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Row(children: [Icon(icon, size: 18, color: _MedicationViewState._teal), const SizedBox(width: 8), Expanded(child: Text(value, style: const TextStyle(color: Color(0xFF666666))))]));
}

class MedicationEditorView extends StatefulWidget {
  const MedicationEditorView({super.key, this.medication});
  final MedicationSchedule? medication;

  @override
  State<MedicationEditorView> createState() => _MedicationEditorViewState();
}

class _MedicationEditorViewState extends State<MedicationEditorView> {
  static const Color _teal = Color(0xFF5DADA4);
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _dosageController;
  late final TextEditingController _durationController;
  late String _frequency;
  late DateTime _startDate;
  late DateTime _endDate;
  late TimeOfDay _reminderTime;
  int _interval = 2;
  final Set<int> _weekdays = {};

  static const List<String> _frequencyOptions = ['Every day', 'Every 2 days', 'Every 3 days', 'Every 4 days', 'Twice a week', 'Weekly', 'Specific weekdays', 'Custom interval'];
  static const List<String> _weekdayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  void initState() {
    super.initState();
    final m = widget.medication;
    _nameController = TextEditingController(text: m?.name ?? '');
    _dosageController = TextEditingController(text: m?.dosage ?? '');
    _durationController = TextEditingController(
      text: '${(m?.endDate.difference(m.startDate).inDays ?? 30) + 1}',
    );
    _frequency = m?.frequencyType ?? 'Every day';
    _startDate = m?.startDate ?? DateTime.now();
    _endDate = m?.endDate ?? DateTime.now().add(const Duration(days: 30));
    _reminderTime = m?.reminderTime ?? const TimeOfDay(hour: 8, minute: 0);
    _interval = m?.intervalDays ?? 2;
    _weekdays.addAll(m?.weekdays ?? []);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _dosageController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool isStart}) async {
    final selected = await showDatePicker(context: context, initialDate: isStart ? _startDate : _endDate, firstDate: isStart ? DateTime(2000) : _startDate, lastDate: DateTime(2100));
    if (selected != null) setState(() { if (isStart) {
      _startDate = selected;
      final duration = int.tryParse(_durationController.text) ?? 1;
      _endDate = _startDate.add(Duration(days: duration - 1));
    } else {
      _endDate = selected;
      _durationController.text = '${_endDate.difference(_startDate).inDays + 1}';
    } });
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(context: context, initialTime: _reminderTime);
    if (time != null) setState(() => _reminderTime = time);
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final duration = int.tryParse(_durationController.text.trim());
    if (duration == null || duration < 1) { _showError('Enter a valid duration in days.'); return; }
    _endDate = _startDate.add(Duration(days: duration - 1));
    if (_endDate.isBefore(_startDate)) { _showError('Duration must be at least 1 day.'); return; }
    if ((_frequency == 'Twice a week' || _frequency == 'Specific weekdays') && _weekdays.isEmpty) { _showError('Please select at least one weekday.'); return; }
    final schedule = MedicationSchedule(
      name: _nameController.text.trim(), dosage: _dosageController.text.trim(), frequencyType: _frequency,
      startDate: _startDate, endDate: _endDate, reminderTime: _reminderTime,
      intervalDays: _frequency == 'Custom interval' ? _interval : _frequency == 'Every 2 days' ? 2 : _frequency == 'Every 3 days' ? 3 : _frequency == 'Every 4 days' ? 4 : _frequency == 'Every day' ? 1 : null,
      weekdays: (_frequency == 'Twice a week' || _frequency == 'Specific weekdays' || _frequency == 'Weekly') ? (_weekdays.toList()..sort()) : [],
    );
    Navigator.pop(context, schedule);
  }

  void _showError(String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) {
    final requiresWeekdays =
        _frequency == 'Twice a week' ||
            _frequency == 'Specific weekdays' ||
            _frequency == 'Weekly';

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F0),
      appBar: AppBar(
        title: Text(
          widget.medication == null
              ? 'Add Medication'
              : 'Edit Medication',
        ),
        backgroundColor: const Color(0xFFF5F5F0),
        foregroundColor: const Color(0xFF2D2D2D),
        elevation: 0,
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              const Text(
                'Medication details',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Configure this medication and its reminder.',
                style: TextStyle(color: Color(0xFF777777)),
              ),
              const SizedBox(height: 20),

              _fieldLabel('Medication name'),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: _inputDecoration('e.g., Medication name'),
                validator: (v) =>
                v == null || v.trim().isEmpty
                    ? 'Enter the medication name'
                    : null,
              ),

              const SizedBox(height: 16),
              _fieldLabel('Dosage'),
              TextFormField(
                controller: _dosageController,
                decoration: _inputDecoration('e.g., 1 tablet, 5 ml'),
                validator: (v) =>
                v == null || v.trim().isEmpty
                    ? 'Enter the dosage'
                    : null,
              ),

              const SizedBox(height: 16),
              _fieldLabel('Frequency'),
              DropdownButtonFormField<String>(
                value: _frequency,
                isExpanded: true,
                decoration: _inputDecoration('Select frequency'),
                items: _frequencyOptions
                    .map(
                      (f) => DropdownMenuItem(
                    value: f,
                    child: Text(f),
                  ),
                )
                    .toList(),
                onChanged: (v) {
                  setState(() {
                    _frequency = v!;

                    if (_frequency == 'Weekly' &&
                        _weekdays.length > 1) {
                      final first = _weekdays.first;
                      _weekdays.clear();
                      _weekdays.add(first);
                    }

                    if (_frequency == 'Twice a week' &&
                        _weekdays.length > 2) {
                      _weekdays.removeWhere(
                            (d) =>
                        d != _weekdays.first &&
                            d != _weekdays.last,
                      );
                    }
                  });
                },
              ),

              if (_frequency == 'Custom interval') ...[
                const SizedBox(height: 12),
                _fieldLabel('Repeat every'),
                DropdownButtonFormField<int>(
                  value: _interval,
                  decoration: _inputDecoration('Days'),
                  items: List.generate(30, (i) => i + 1)
                      .map(
                        (n) => DropdownMenuItem(
                      value: n,
                      child: Text(
                        '$n day${n == 1 ? '' : 's'}',
                      ),
                    ),
                  )
                      .toList(),
                  onChanged: (v) {
                    setState(() {
                      _interval = v ?? 2;
                    });
                  },
                ),
              ],

              if (requiresWeekdays) ...[
                const SizedBox(height: 12),
                _fieldLabel(
                  _frequency == 'Weekly'
                      ? 'Select a day'
                      : 'Select days',
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: List.generate(7, (i) {
                    final selected = _weekdays.contains(i + 1);

                    return FilterChip(
                      label: Text(_weekdayNames[i]),
                      selected: selected,
                      selectedColor: const Color(0xFFE0F2EE),
                      onSelected: (on) {
                        setState(() {
                          if (_frequency == 'Weekly') {
                            _weekdays.clear();
                          }

                          if (on) {
                            if (_frequency != 'Twice a week' ||
                                _weekdays.length < 2) {
                              _weekdays.add(i + 1);
                            }
                          } else {
                            _weekdays.remove(i + 1);
                          }
                        });
                      },
                    );
                  }),
                ),

                if (_frequency == 'Twice a week')
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text(
                      'Select exactly two days.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF777777),
                      ),
                    ),
                  ),
              ],

              const SizedBox(height: 16),
              _fieldLabel('Start date'),
              _dateTile(
                _startDate,
                    () => _pickDate(isStart: true),
              ),

              const SizedBox(height: 16),
              _fieldLabel('Duration (days)'),
              TextFormField(
                controller: _durationController,
                keyboardType: TextInputType.number,
                decoration: _inputDecoration('Enter duration in days'),
                validator: (value) {
                  final days = int.tryParse(value?.trim() ?? '');
                  return days == null || days < 1
                      ? 'Enter a duration of at least 1 day'
                      : null;
                },
                onChanged: (value) {
                  final days = int.tryParse(value.trim());
                  if (days != null && days > 0) {
                    setState(() => _endDate = _startDate.add(Duration(days: days - 1)));
                  }
                },
              ),

              const SizedBox(height: 16),
              _fieldLabel('End date'),
              _dateTile(
                _endDate,
                    () => _pickDate(isStart: false),
              ),

              const SizedBox(height: 16),
              _fieldLabel('Reminder time'),
              ListTile(
                contentPadding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                tileColor: Colors.white,
                leading: const Icon(
                  Icons.alarm_outlined,
                  color: _teal,
                ),
                title: Text(_reminderTime.format(context)),
                trailing: const Icon(Icons.chevron_right),
                onTap: _pickTime,
              ),

              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFE5F3F0),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Schedule preview',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF286E65),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _previewDates(_currentSchedulePreview()),
                      style: const TextStyle(
                        color: Color(0xFF286E65),
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _teal,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    'Save Medication',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  MedicationSchedule _currentSchedulePreview() => MedicationSchedule(name: _nameController.text, dosage: _dosageController.text, frequencyType: _frequency, startDate: _startDate, endDate: _endDate, reminderTime: _reminderTime, intervalDays: _frequency == 'Custom interval' ? _interval : _frequency == 'Every 2 days' ? 2 : _frequency == 'Every 3 days' ? 3 : _frequency == 'Every 4 days' ? 4 : _frequency == 'Every day' ? 1 : null, weekdays: _weekdays.toList());

  Widget _fieldLabel(String label) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(label, style: const TextStyle(fontWeight: FontWeight.w500, color: Color(0xFF5A5A5A))));
  InputDecoration _inputDecoration(String hint) => InputDecoration(hintText: hint, filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none), contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15));
  Widget _dateTile(DateTime date, VoidCallback onTap) => ListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), tileColor: Colors.white, leading: const Icon(Icons.calendar_today_outlined, color: _teal), title: Text(_date(date)), trailing: const Icon(Icons.chevron_right), onTap: onTap);
}

String _frequencyLabel(MedicationSchedule m) {
  if (m.frequencyType == 'Twice a week' || m.frequencyType == 'Specific weekdays' || m.frequencyType == 'Weekly') return '${m.frequencyType}: ${m.weekdays.map(_weekdayName).join(', ')}';
  if (m.frequencyType == 'Custom interval') return 'Every ${m.intervalDays} days';
  return m.frequencyType;
}

String _previewDates(MedicationSchedule m) {
  final dates = _generateDates(m).take(6).toList();
  if (dates.isEmpty) return 'Select a frequency and date range to preview.';
  final formatted = dates.map(_date).join(' • ');
  return dates.length == 6 && _generateDates(m).length > 6 ? '$formatted • …' : formatted;
}

List<DateTime> _generateDates(MedicationSchedule m) {
  final result = <DateTime>[];
  final start = DateTime(m.startDate.year, m.startDate.month, m.startDate.day);
  final end = DateTime(m.endDate.year, m.endDate.month, m.endDate.day);
  if (end.isBefore(start)) return result;
  if (m.frequencyType == 'Every day' || m.frequencyType == 'Every 2 days' || m.frequencyType == 'Every 3 days' || m.frequencyType == 'Every 4 days' || m.frequencyType == 'Custom interval') {
    final interval = m.intervalDays ?? (m.frequencyType == 'Every day' ? 1 : m.frequencyType == 'Every 2 days' ? 2 : m.frequencyType == 'Every 3 days' ? 3 : m.frequencyType == 'Every 4 days' ? 4 : 1);
    for (var date = start; !date.isAfter(end) && result.length < 1000; date = date.add(Duration(days: interval))) {
      result.add(date);
    }
  } else {
    final days = m.weekdays.toSet();
    for (var date = start; !date.isAfter(end) && result.length < 1000; date = date.add(const Duration(days: 1))) {
      if (days.contains(date.weekday)) result.add(date);
    }
  }
  return result;
}

String _weekdayName(int weekday) => const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][weekday - 1];
String _date(DateTime date) => '${date.day.toString().padLeft(2, '0')} ${_month(date.month)} ${date.year}';
String _month(int month) => const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][month - 1];

