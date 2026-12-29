import 'package:material_ui/material_ui.dart';

import '../models/reminder.dart';
import '../models/saved_place.dart';
import '../theme/app_theme.dart';
import '../theme/design_tokens.dart';
import '../utils/validation_helpers.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_text_input.dart';
import '../widgets/status_badge.dart';

/// Opens a modal bottom sheet to create a new [Reminder] or edit [existing].
Future<Reminder?> showReminderFormSheet(
  BuildContext context, {
  Reminder? existing,
  List<SavedPlace> savedPlaces = const <SavedPlace>[],
  List<String> categories = ReminderCategories.defaults,
  DateTime? initialDate,
}) {
  return showModalBottomSheet<Reminder>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => ReminderFormSheet(
      existing: existing,
      savedPlaces: savedPlaces,
      categories: categories,
      initialDate: initialDate,
    ),
  );
}

/// Form sheet for creating or editing a [Reminder] with validation and
/// configurable location geofence settings.
class ReminderFormSheet extends StatefulWidget {
  const ReminderFormSheet({
    super.key,
    this.existing,
    this.savedPlaces = const <SavedPlace>[],
    this.categories = ReminderCategories.defaults,
    this.initialDate,
  });

  final Reminder? existing;
  final List<SavedPlace> savedPlaces;
  final List<String> categories;
  final DateTime? initialDate;

  @override
  State<ReminderFormSheet> createState() => _ReminderFormSheetState();
}

class _ReminderFormSheetState extends State<ReminderFormSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _locationController;
  late final TextEditingController _notesController;
  late final TextEditingController _intervalController;

  late String _category;
  late List<String> _availableCategories;
  late ReminderPriority _priority;
  late RecurrenceRule _recurrence;
  late bool _isPaused;
  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;

  bool _attachLocationTrigger = false;
  SavedPlace? _selectedPlace;
  GeofenceTrigger _trigger = GeofenceTrigger.arrive;
  double _radiusMeters = 250;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _locationController =
        TextEditingController(text: existing?.locationName ?? '');
    _notesController = TextEditingController(text: existing?.notes ?? '');
    _intervalController = TextEditingController(
      text: (existing?.customIntervalDays ?? 2).toString(),
    );
    _category = existing?.category ?? ReminderCategories.personal;
    _availableCategories = <String>{
      ...widget.categories,
      _category,
    }.toList();
    _priority = existing?.priority ?? ReminderPriority.medium;
    _recurrence = existing?.recurrence ?? RecurrenceRule.oneTime;
    _isPaused = existing?.isPaused ?? false;

    final due = existing?.dueAt;
    if (due != null) {
      _selectedDate = DateTime(due.year, due.month, due.day);
      _selectedTime = TimeOfDay(hour: due.hour, minute: due.minute);
    } else if (widget.initialDate != null) {
      final d = widget.initialDate!;
      _selectedDate = DateTime(d.year, d.month, d.day);
      _selectedTime = const TimeOfDay(hour: 9, minute: 0);
    }

    if (existing?.savedPlaceId != null && existing!.savedPlaceId!.isNotEmpty) {
      _attachLocationTrigger = true;
      _trigger = existing.trigger;
      _radiusMeters = (existing.radiusMeters ?? 250).clamp(50, 2000);
      final matches = widget.savedPlaces
          .where((p) => p.id == existing.savedPlaceId)
          .toList(growable: false);
      if (matches.isNotEmpty) {
        _selectedPlace = matches.first;
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _notesController.dispose();
    _intervalController.dispose();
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

  Future<void> _addCustomCategory() async {
    final created = await showDialog<String>(
      context: context,
      builder: (_) => const _CustomCategoryDialog(),
    );

    if (created != null && created.isNotEmpty && mounted) {
      setState(() {
        if (!_availableCategories.any(
          (c) => c.toLowerCase() == created.toLowerCase(),
        )) {
          _availableCategories.add(created);
        }
        _category = created;
      });
    }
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
    final place = _attachLocationTrigger ? _selectedPlace : null;

    final customDays = _recurrence == RecurrenceRule.custom
        ? (int.tryParse(_intervalController.text.trim()) ?? 1).clamp(1, 365)
        : 1;

    final reminder = Reminder(
      id: existing?.id ?? 'rem_${now.microsecondsSinceEpoch}',
      title: ValidationHelpers.sanitize(_titleController.text),
      locationName: place != null
          ? place.name
          : ValidationHelpers.sanitize(_locationController.text),
      savedPlaceId: place?.id ?? (_attachLocationTrigger ? existing?.savedPlaceId : null),
      latitude: place?.latitude ?? (_attachLocationTrigger ? existing?.latitude : null),
      longitude: place?.longitude ?? (_attachLocationTrigger ? existing?.longitude : null),
      trigger: _trigger,
      radiusMeters: _attachLocationTrigger ? _radiusMeters.roundToDouble() : null,
      notes: ValidationHelpers.sanitize(_notesController.text),
      category: _category,
      priority: _priority,
      recurrence: _recurrence,
      customIntervalDays: customDays,
      isPaused: _recurrence == RecurrenceRule.oneTime ? false : _isPaused,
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
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Location trigger'),
                subtitle: const Text(
                  'Trigger on arrival or departure at a saved place',
                ),
                value: _attachLocationTrigger,
                onChanged: (value) {
                  setState(() {
                    _attachLocationTrigger = value;
                    if (value && _selectedPlace == null && widget.savedPlaces.isNotEmpty) {
                      _selectedPlace = widget.savedPlaces.first;
                      _radiusMeters =
                          _selectedPlace!.radiusMeters.clamp(50, 2000);
                    }
                  });
                },
              ),
              if (_attachLocationTrigger) ...[
                AppCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<SavedPlace>(
                        initialValue: _selectedPlace,
                        decoration: const InputDecoration(
                          labelText: 'Saved place',
                          prefixIcon: Icon(Icons.place_outlined),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.all(
                              Radius.circular(AppRadii.md),
                            ),
                          ),
                        ),
                        items: [
                          for (final place in widget.savedPlaces)
                            DropdownMenuItem<SavedPlace>(
                              value: place,
                              child: Text(
                                place.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (place) {
                          setState(() {
                            _selectedPlace = place;
                            if (place != null) {
                              _radiusMeters = place.radiusMeters.clamp(50, 2000);
                            }
                          });
                        },
                        validator: (value) {
                          if (!_attachLocationTrigger) {
                            return null;
                          }
                          if (widget.savedPlaces.isEmpty) {
                            return 'Save a place on the Map first.';
                          }
                          if (value == null) {
                            return 'Please select a saved place.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text('Trigger when', style: theme.textTheme.titleSmall),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: [
                          for (final t in GeofenceTrigger.values)
                            ChoiceChip(
                              label: Text(t.label),
                              selected: _trigger == t,
                              onSelected: (_) => setState(() => _trigger = t),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Geofence radius',
                            style: theme.textTheme.titleSmall,
                          ),
                          StatusBadge(
                            label: '${_radiusMeters.round()} m',
                            color: AppColors.brandPrimary,
                          ),
                        ],
                      ),
                      Slider(
                        value: _radiusMeters,
                        min: 50,
                        max: 2000,
                        divisions: 39,
                        label: '${_radiusMeters.round()} m',
                        onChanged: (v) => setState(() => _radiusMeters = v),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ] else ...[
                AppTextInput(
                  controller: _locationController,
                  label: 'Location (optional)',
                  hint: 'City Pharmacy, Main St',
                  prefixIcon: Icons.location_on_outlined,
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              Text('Category', style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final cat in _availableCategories)
                    ChoiceChip(
                      label: Text(cat),
                      selected: _category == cat,
                      onSelected: (_) => setState(() => _category = cat),
                    ),
                  ActionChip(
                    avatar: const Icon(Icons.add, size: 16),
                    label: const Text('Custom'),
                    onPressed: _addCustomCategory,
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
              const SizedBox(height: AppSpacing.md),
              Text('Repeat', style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final rule in RecurrenceRule.values)
                    ChoiceChip(
                      label: Text(rule.label),
                      selected: _recurrence == rule,
                      onSelected: (_) => setState(() {
                        _recurrence = rule;
                        if (rule == RecurrenceRule.oneTime) {
                          _isPaused = false;
                        }
                      }),
                    ),
                ],
              ),
              if (_recurrence == RecurrenceRule.custom) ...[
                const SizedBox(height: AppSpacing.md),
                AppTextInput(
                  controller: _intervalController,
                  label: 'Repeat every (days)',
                  hint: '3',
                  prefixIcon: Icons.repeat,
                  keyboardType: TextInputType.number,
                  validator: (v) {
                    if (_recurrence != RecurrenceRule.custom) {
                      return null;
                    }
                    final parsed = int.tryParse((v ?? '').trim());
                    if (parsed == null || parsed < 1 || parsed > 365) {
                      return 'Enter a number of days between 1 and 365.';
                    }
                    return null;
                  },
                ),
              ],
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

class _CustomCategoryDialog extends StatefulWidget {
  const _CustomCategoryDialog();

  @override
  State<_CustomCategoryDialog> createState() => _CustomCategoryDialogState();
}

class _CustomCategoryDialogState extends State<_CustomCategoryDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Custom category'),
      content: Form(
        key: _formKey,
        child: AppTextInput(
          controller: _controller,
          label: 'Category name',
          hint: 'Fitness, Travel, Finance',
          autofocus: true,
          validator: (v) =>
              ValidationHelpers.validateRequired(v, field: 'Category name') ??
              ValidationHelpers.validateSafeText(v, field: 'Category name'),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) {
              return;
            }
            Navigator.of(context).pop(
              ValidationHelpers.sanitize(_controller.text),
            );
          },
          child: const Text('Add'),
        ),
      ],
    );
  }
}
