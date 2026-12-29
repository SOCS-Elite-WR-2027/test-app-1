import 'package:material_ui/material_ui.dart';

import '../models/reminder.dart';
import '../theme/app_theme.dart';
import '../theme/design_tokens.dart';
import '../utils/validation_helpers.dart';
import '../widgets/app_button.dart';
import '../widgets/app_text_input.dart';

/// Opens a modal bottom sheet to create a new [Reminder] or edit [existing].
Future<Reminder?> showReminderFormSheet(
  BuildContext context, {
  Reminder? existing,
}) {
  return showModalBottomSheet<Reminder>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => ReminderFormSheet(existing: existing),
  );
}

/// Form sheet for creating or editing a [Reminder] with validation.
class ReminderFormSheet extends StatefulWidget {
  const ReminderFormSheet({super.key, this.existing});

  final Reminder? existing;

  @override
  State<ReminderFormSheet> createState() => _ReminderFormSheetState();
}

class _ReminderFormSheetState extends State<ReminderFormSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _locationController;
  late final TextEditingController _notesController;

  late ReminderCategory _category;
  late ReminderPriority _priority;
  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _locationController =
        TextEditingController(text: existing?.locationName ?? '');
    _notesController = TextEditingController(text: existing?.notes ?? '');
    _category = existing?.category ?? ReminderCategory.general;
    _priority = existing?.priority ?? ReminderPriority.medium;

    final due = existing?.dueAt;
    if (due != null) {
      _selectedDate = DateTime(due.year, due.month, due.day);
      _selectedTime = TimeOfDay(hour: due.hour, minute: due.minute);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final initial = _selectedDate ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() {
      _selectedDate = picked;
      _selectedTime ??= const TimeOfDay(hour: 9, minute: 0);
    });
  }

  Future<void> _pickTime() async {
    final initial = _selectedTime ?? const TimeOfDay(hour: 9, minute: 0);
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() {
      _selectedDate ??= DateTime.now();
      _selectedTime = picked;
    });
  }

  void _clearSchedule() {
    setState(() {
      _selectedDate = null;
      _selectedTime = null;
    });
  }

  DateTime? _buildDueAt() {
    final date = _selectedDate;
    if (date == null) {
      return null;
    }
    final time = _selectedTime ?? const TimeOfDay(hour: 9, minute: 0);
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  String _formatDate(DateTime date) {
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '${date.year}-$m-$d';
  }

  String _formatTime(TimeOfDay time) {
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  void _save() {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    final now = DateTime.now();
    final existing = widget.existing;
    final reminder = Reminder(
      id: existing?.id ?? 'rem_${now.microsecondsSinceEpoch}',
      title: ValidationHelpers.sanitize(_titleController.text),
      locationName: ValidationHelpers.sanitize(_locationController.text),
      notes: ValidationHelpers.sanitize(_notesController.text),
      category: _category,
      priority: _priority,
      dueAt: _buildDueAt(),
      isCompleted: existing?.isCompleted ?? false,
      createdAt: existing?.createdAt ?? now,
    );
    Navigator.of(context).pop(reminder);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.xl,
          0,
          AppSpacing.xl,
          AppSpacing.xl + bottomInset,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _isEditing ? 'Edit Reminder' : 'New Reminder',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextInput(
                controller: _titleController,
                label: 'Title',
                hint: 'Pick up prescription',
                prefixIcon: Icons.notifications_active_outlined,
                textInputAction: TextInputAction.next,
                validator: (v) =>
                    ValidationHelpers.validateRequired(v, field: 'Title') ??
                    ValidationHelpers.validateSafeText(v, field: 'Title'),
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextInput(
                controller: _notesController,
                label: 'Notes (optional)',
                hint: 'Bring ID card and insurance',
                prefixIcon: Icons.notes_outlined,
                maxLines: 2,
                validator: (v) =>
                    ValidationHelpers.validateSafeText(v, field: 'Notes'),
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextInput(
                controller: _locationController,
                label: 'Location (optional)',
                hint: 'City Pharmacy, Main St',
                prefixIcon: Icons.location_on_outlined,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Category', style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final cat in ReminderCategory.values)
                    ChoiceChip(
                      label: Text(cat.label),
                      selected: _category == cat,
                      onSelected: (_) => setState(() => _category = cat),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Priority', style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final priority in ReminderPriority.values)
                    ChoiceChip(
                      label: Text(priority.label),
                      selected: _priority == priority,
                      selectedColor: priority == ReminderPriority.high
                          ? AppColors.danger.withValues(alpha: 0.18)
                          : null,
                      onSelected: (_) => setState(() => _priority = priority),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Date & Time', style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.calendar_today_outlined, size: 18),
                    label: Text(
                      _selectedDate == null
                          ? 'Pick date'
                          : _formatDate(_selectedDate!),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _pickTime,
                    icon: const Icon(Icons.access_time_outlined, size: 18),
                    label: Text(
                      _selectedTime == null
                          ? 'Pick time'
                          : _formatTime(_selectedTime!),
                    ),
                  ),
                  if (_selectedDate != null)
                    TextButton(
                      onPressed: _clearSchedule,
                      child: const Text('Clear'),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              AppButton(
                label: _isEditing ? 'Update reminder' : 'Save reminder',
                icon: Icons.check,
                expanded: true,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
