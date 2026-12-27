import 'package:flutter/material.dart';

import 'medication_viewmodel.dart';

const Color _teal = Color(0xFF5DADA4);

// ---------------------------------------------------------------------------
// Medication list screen
// ---------------------------------------------------------------------------

class MedicationView extends StatefulWidget {
  const MedicationView({super.key, this.initialMedications = const []});

  final List<MedicationSchedule> initialMedications;

  @override
  State<MedicationView> createState() => _MedicationViewState();
}

class _MedicationViewState extends State<MedicationView> {
  late final MedicationViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = MedicationViewModel(initialMedications: widget.initialMedications);
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _openEditor({MedicationSchedule? existing, int? index}) async {
    final result = await Navigator.push<MedicationSchedule>(
      context,
      MaterialPageRoute(
        builder: (_) => MedicationEditorView(medication: existing?.copy()),
      ),
    );
    if (result == null || !mounted) return;
    _viewModel.saveMedication(result, index: index);
  }

  void _finish() => Navigator.pop(context, _viewModel.result);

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
        child: ListenableBuilder(
          listenable: _viewModel,
          builder: (context, _) {
            final medications = _viewModel.medications;
            return Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                    children: [
                      const Text('Manage your medications', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: Color(0xFF2D2D2D))),
                      const SizedBox(height: 8),
                      const Text('Add medication details once. Your schedule dates and reminders will be calculated automatically.', style: TextStyle(color: Color(0xFF737373), height: 1.4)),
                      const SizedBox(height: 20),
                      if (_viewModel.isEmpty)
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
                      ...List.generate(medications.length, (i) => _MedicationCard(
                        medication: medications[i],
                        onEdit: () => _openEditor(existing: medications[i], index: i),
                        onDelete: () => _viewModel.removeMedication(i),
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
            );
          },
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
            const CircleAvatar(backgroundColor: Color(0xFFE5F3F0), child: Icon(Icons.medication, color: _teal)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(medication.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)), Text(medication.dosage, style: const TextStyle(color: Color(0xFF777777)))])),
            IconButton(tooltip: 'Edit', onPressed: onEdit, icon: const Icon(Icons.edit_outlined, color: _teal)),
            IconButton(tooltip: 'Delete', onPressed: onDelete, icon: const Icon(Icons.delete_outline, color: Colors.redAccent)),
          ]),
          const SizedBox(height: 12),
          _info(Icons.repeat, frequencyLabel(medication)),
          _info(Icons.calendar_today_outlined, '${formatDate(medication.startDate)} – ${formatDate(medication.endDate)}'),
          _info(Icons.alarm_outlined, medication.reminderTime.format(context)),
          const SizedBox(height: 8),
          const Text('Upcoming dates', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(previewDates(medication), style: const TextStyle(color: _teal, height: 1.4)),
        ]),
      ),
    );
  }

  Widget _info(IconData icon, String value) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Row(children: [Icon(icon, size: 18, color: _teal), const SizedBox(width: 8), Expanded(child: Text(value, style: const TextStyle(color: Color(0xFF666666))))]));
}

// ---------------------------------------------------------------------------
// Medication editor screen
// ---------------------------------------------------------------------------

class MedicationEditorView extends StatefulWidget {
  const MedicationEditorView({super.key, this.medication});
  final MedicationSchedule? medication;

  @override
  State<MedicationEditorView> createState() => _MedicationEditorViewState();
}

class _MedicationEditorViewState extends State<MedicationEditorView> {
  final _formKey = GlobalKey<FormState>();
  late final MedicationEditorViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = MedicationEditorViewModel(medication: widget.medication);
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool isStart}) async {
    final selected = await showDatePicker(
      context: context,
      initialDate: isStart ? _viewModel.startDate : _viewModel.endDate,
      firstDate: isStart ? DateTime(2000) : _viewModel.startDate,
      lastDate: DateTime(2100),
    );
    if (selected == null) return;
    if (isStart) {
      _viewModel.setStartDate(selected);
    } else {
      _viewModel.setEndDate(selected);
    }
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(context: context, initialTime: _viewModel.reminderTime);
    if (time != null) _viewModel.setReminderTime(time);
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final error = _viewModel.validateSchedule();
    if (error != null) {
      _showError(error);
      return;
    }
    Navigator.pop(context, _viewModel.buildSchedule());
  }

  void _showError(String message) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F0),
      appBar: AppBar(
        title: Text(_viewModel.isEditing ? 'Edit Medication' : 'Add Medication'),
        backgroundColor: const Color(0xFFF5F5F0),
        foregroundColor: const Color(0xFF2D2D2D),
        elevation: 0,
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _viewModel,
          builder: (context, _) {
            return Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                children: [
                  const Text(
                    'Medication details',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Configure this medication and its reminder.',
                    style: TextStyle(color: Color(0xFF777777)),
                  ),
                  const SizedBox(height: 20),

                  _fieldLabel('Medication name'),
                  TextFormField(
                    controller: _viewModel.nameController,
                    textCapitalization: TextCapitalization.words,
                    onTap: () => _viewModel.errors.clear('name'),
                    onChanged: (_) => _viewModel.errors.clear('name'),
                    decoration: _inputDecoration('e.g., Medication name')
                        .copyWith(errorText: _viewModel.errors.fieldError('name')),
                  ),

                  // Dosage
                  TextFormField(
                    controller: _viewModel.dosageController,
                    onTap: () => _viewModel.errors.clear('dosage'),
                    onChanged: (_) => _viewModel.errors.clear('dosage'),
                    decoration: _inputDecoration('e.g., 1 tablet, 5 ml')
                        .copyWith(errorText: _viewModel.errors.fieldError('dosage')),
                  ),

                  const SizedBox(height: 16),
                  _fieldLabel('Frequency'),
                  DropdownButtonFormField<String>(
                    value: _viewModel.frequency,
                    isExpanded: true,
                    decoration: _inputDecoration('Select frequency'),
                    items: MedicationEditorViewModel.frequencyOptions
                        .map((f) => DropdownMenuItem(value: f, child: Text(f)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) _viewModel.setFrequency(v);
                    },
                  ),

                  if (_viewModel.isCustomInterval) ...[
                    const SizedBox(height: 12),
                    _fieldLabel('Repeat every'),
                    DropdownButtonFormField<int>(
                      value: _viewModel.interval,
                      decoration: _inputDecoration('Days'),
                      items: List.generate(30, (i) => i + 1)
                          .map((n) => DropdownMenuItem(
                        value: n,
                        child: Text('$n day${n == 1 ? '' : 's'}'),
                      ))
                          .toList(),
                      onChanged: _viewModel.setInterval,
                    ),
                  ],

                  if (_viewModel.requiresWeekdays) ...[
                    const SizedBox(height: 12),
                    _fieldLabel(_viewModel.frequency == 'Weekly' ? 'Select a day' : 'Select days'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: List.generate(7, (i) {
                        final weekday = i + 1;
                        return FilterChip(
                          label: Text(MedicationEditorViewModel.weekdayNames[i]),
                          selected: _viewModel.isWeekdaySelected(weekday),
                          selectedColor: const Color(0xFFE0F2EE),
                          onSelected: (on) => _viewModel.toggleWeekday(weekday, on),
                        );
                      }),
                    ),
                    if (_viewModel.frequency == 'Twice a week')
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Text(
                          'Select exactly two days.',
                          style: TextStyle(fontSize: 12, color: Color(0xFF777777)),
                        ),
                      ),
                  ],

                  const SizedBox(height: 16),
                  _fieldLabel('Start date'),
                  _dateTile(_viewModel.startDate, () => _pickDate(isStart: true)),

                  const SizedBox(height: 16),
                  _fieldLabel('Duration (days)'),
                  TextFormField(
                    controller: _viewModel.durationController,
                    keyboardType: TextInputType.number,
                    onTap: () => _viewModel.errors.clear('duration'),
                    onChanged: (value) {
                      _viewModel.errors.clear('duration');
                      _viewModel.onDurationChanged(value);
                    },
                    decoration: _inputDecoration('Enter duration in days')
                        .copyWith(errorText: _viewModel.errors.fieldError('duration')),
                  ),
                  const SizedBox(height: 16),
                  _fieldLabel('End date'),
                  _dateTile(_viewModel.endDate, () => _pickDate(isStart: false)),

                  const SizedBox(height: 16),
                  _fieldLabel('Reminder time'),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    tileColor: Colors.white,
                    leading: const Icon(Icons.alarm_outlined, color: _teal),
                    title: Text(_viewModel.reminderTime.format(context)),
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
                          style: TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF286E65)),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          previewDates(_viewModel.previewSchedule),
                          style: const TextStyle(color: Color(0xFF286E65), height: 1.5),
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
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        elevation: 0,
                      ),
                      child: const Text(
                        'Save Medication',
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _fieldLabel(String label) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(label, style: const TextStyle(fontWeight: FontWeight.w500, color: Color(0xFF5A5A5A))));

  InputDecoration _inputDecoration(String hint) => InputDecoration(hintText: hint, filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none), contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15));

  Widget _dateTile(DateTime date, VoidCallback onTap) => ListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), tileColor: Colors.white, leading: const Icon(Icons.calendar_today_outlined, color: _teal), title: Text(formatDate(date)), trailing: const Icon(Icons.chevron_right), onTap: onTap);
}
