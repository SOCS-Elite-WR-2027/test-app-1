import 'package:material_ui/material_ui.dart';

import '../models/reminder.dart';
import '../services/auth_service.dart';
import '../services/sharing_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/design_tokens.dart';
import '../utils/validation_helpers.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_text_input.dart';
import '../widgets/responsive_container.dart';
import '../widgets/status_badge.dart';
import 'reminder_form_sheet.dart';

/// Detail view for inspecting, completing, editing, sharing, or deleting a [Reminder].
class ReminderDetailScreen extends StatelessWidget {
  ReminderDetailScreen({
    super.key,
    required this.reminderId,
    required this.appState,
    this.currentUser,
    SharingService? sharingService,
    this.referenceTime,
  }) : _sharingService = sharingService ?? AppSharingService();

  final String reminderId;
  final AppState appState;
  final AuthUser? currentUser;
  final SharingService _sharingService;
  final DateTime? referenceTime;

  Color _statusColor(ReminderStatus status) {
    switch (status) {
      case ReminderStatus.upcoming:
        return AppColors.info;
      case ReminderStatus.completed:
        return AppColors.success;
      case ReminderStatus.pending:
        return AppColors.warning;
      case ReminderStatus.overdue:
        return AppColors.danger;
    }
  }

  Color _priorityColor(ReminderPriority priority) {
    switch (priority) {
      case ReminderPriority.low:
        return AppColors.info;
      case ReminderPriority.medium:
        return AppColors.warning;
      case ReminderPriority.high:
        return AppColors.danger;
    }
  }

  String _formatDateTime(DateTime dt) {
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '${dt.year}-$m-$d $h:$min';
  }

  Future<void> _editReminder(BuildContext context, Reminder current) async {
    final updated = await showReminderFormSheet(
      context,
      existing: current,
      savedPlaces: appState.savedPlaces,
      categories: appState.allCategories,
    );
    if (updated != null) {
      await appState.updateReminder(updated);
    }
  }

  Future<void> _inviteCollaborator(
    BuildContext context,
    Reminder current,
  ) async {
    final invited = await showDialog<Reminder>(
      context: context,
      builder: (_) => _ShareReminderDialog(
        reminder: current,
        currentUser: currentUser,
        sharingService: _sharingService,
      ),
    );
    if (invited != null) {
      await appState.updateReminder(invited);
    }
  }

  Future<void> _confirmDelete(BuildContext context, Reminder current) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete reminder?'),
        content: Text('Remove "${current.title}" from your saved reminders?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'Delete',
              style: TextStyle(color: Theme.of(dialogContext).colorScheme.error),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await appState.deleteReminder(current.id);
      if (context.mounted) {
        Navigator.of(context).pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final match = appState.reminders
            .where((r) => r.id == reminderId)
            .toList(growable: false);
        if (match.isEmpty) {
          return Scaffold(
            appBar: AppBar(title: const Text('Reminder')),
            body: const Center(child: Text('Reminder not found.')),
          );
        }

        final reminder = match.first;
        if (currentUser != null &&
            !_sharingService.canView(reminder, currentUser)) {
          return Scaffold(
            appBar: AppBar(title: const Text('Reminder')),
            body: const Center(
              child: Text('You do not have access to this reminder.'),
            ),
          );
        }

        final canManage = currentUser == null ||
            _sharingService.canManageSharing(reminder, currentUser);
        final status = reminder.statusAt(referenceTime);
        final width = MediaQuery.sizeOf(context).width;

        return Scaffold(
          appBar: AppBar(
            flexibleSpace: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.brandIndigo,
                    AppColors.brandPrimary,
                    AppColors.brandViolet,
                  ],
                ),
              ),
            ),
            title: const Text('Reminder Details'),
            actions: [
              if (canManage) ...[
                IconButton(
                  tooltip: 'Share reminder',
                  onPressed: () => _inviteCollaborator(context, reminder),
                  icon: const Icon(Icons.person_add_outlined),
                ),
                IconButton(
                  tooltip: 'Edit reminder',
                  onPressed: () => _editReminder(context, reminder),
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: 'Delete reminder',
                  onPressed: () => _confirmDelete(context, reminder),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ],
          ),
          body: SafeArea(
            child: ResponsiveContainer(
              padding: EdgeInsets.zero,
              child: ListView(
                padding: EdgeInsets.all(
                  ResponsiveContainer.horizontalPaddingFor(width),
                ),
                children: [
                  AppCard(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.sm,
                          children: [
                            StatusBadge(
                              label: status.label,
                              color: _statusColor(status),
                            ),
                            StatusBadge(
                              label: reminder.category,
                              color: AppColors.brandPrimary,
                              icon: Icons.folder_outlined,
                            ),
                            StatusBadge(
                              label: '${reminder.priority.label} priority',
                              color: _priorityColor(reminder.priority),
                              icon: Icons.flag_outlined,
                            ),
                            if (reminder.isRecurring)
                              StatusBadge(
                                label: reminder.recurrenceSummary,
                                color: reminder.isPaused
                                    ? AppColors.warning
                                    : AppColors.brandViolet,
                                icon: reminder.isPaused
                                    ? Icons.pause_circle_outline
                                    : Icons.repeat,
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        Text(
                          reminder.title,
                          style: theme.textTheme.headlineSmall,
                        ),
                        if (reminder.notes.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            reminder.notes,
                            style: theme.textTheme.bodyLarge,
                          ),
                        ],
                        const SizedBox(height: AppSpacing.lg),
                        if (reminder.locationName.isNotEmpty) ...[
                          Row(
                            children: [
                              Icon(
                                Icons.location_on_outlined,
                                size: 18,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  reminder.hasLocationTrigger &&
                                          reminder.radiusMeters != null
                                      ? '${reminder.locationName} · ${reminder.trigger.label} · ${reminder.radiusMeters!.round()} m radius'
                                      : reminder.locationName,
                                  style: theme.textTheme.bodyMedium,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                        ],
                        Row(
                          children: [
                            Icon(
                              Icons.schedule,
                              size: 18,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Text(
                              reminder.dueAt != null
                                  ? 'Due ${_formatDateTime(reminder.dueAt!)}'
                                  : 'No due date scheduled',
                              style: theme.textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  AppButton(
                    label: reminder.isCompleted
                        ? 'Mark as incomplete'
                        : 'Mark as completed',
                    icon: reminder.isCompleted
                        ? Icons.replay
                        : Icons.check_circle_outline,
                    expanded: true,
                    onPressed: () =>
                        appState.toggleReminderCompleted(reminder.id),
                  ),
                  if (canManage) ...[
                    const SizedBox(height: AppSpacing.md),
                    AppButton(
                      label: 'Share reminder',
                      icon: Icons.person_add_outlined,
                      variant: AppButtonVariant.outline,
                      expanded: true,
                      onPressed: () => _inviteCollaborator(context, reminder),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppButton(
                      label: 'Edit reminder',
                      icon: Icons.edit_outlined,
                      variant: AppButtonVariant.outline,
                      expanded: true,
                      onPressed: () => _editReminder(context, reminder),
                    ),
                    if (reminder.isRecurring && !reminder.isCompleted) ...[
                      const SizedBox(height: AppSpacing.md),
                      AppButton(
                        label: reminder.isPaused ? 'Resume repeat' : 'Pause repeat',
                        icon: reminder.isPaused
                            ? Icons.play_arrow_outlined
                            : Icons.pause_circle_outline,
                        variant: AppButtonVariant.outline,
                        expanded: true,
                        onPressed: () => appState.setReminderPaused(
                          reminder.id,
                          !reminder.isPaused,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppButton(
                        label: 'Cancel repeat',
                        icon: Icons.repeat_one_outlined,
                        variant: AppButtonVariant.outline,
                        expanded: true,
                        onPressed: () => appState.cancelReminderRepeat(reminder.id),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    AppButton(
                      label: 'Delete reminder',
                      icon: Icons.delete_outline,
                      variant: AppButtonVariant.danger,
                      expanded: true,
                      onPressed: () => _confirmDelete(context, reminder),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ShareReminderDialog extends StatefulWidget {
  const _ShareReminderDialog({
    required this.reminder,
    required this.currentUser,
    required this.sharingService,
  });

  final Reminder reminder;
  final AuthUser? currentUser;
  final SharingService sharingService;

  @override
  State<_ShareReminderDialog> createState() => _ShareReminderDialogState();
}

class _ShareReminderDialogState extends State<_ShareReminderDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _invite() async {
    if (_submitting || !_formKey.currentState!.validate()) {
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final updated = await widget.sharingService.inviteUser(
        reminder: widget.reminder,
        inviteeEmail: _emailController.text,
        actor: widget.currentUser,
      );
      if (mounted) {
        Navigator.of(context).pop(updated);
      }
    } on SharingException catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Share reminder'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTextInput(
              controller: _emailController,
              label: 'Registered user email',
              hint: 'friend@example.com',
              prefixIcon: Icons.email_outlined,
              keyboardType: TextInputType.emailAddress,
              enabled: !_submitting,
              validator: (v) =>
                  ValidationHelpers.validateEmail(v, required: true),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                _error!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.error,
                    ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _submitting ? null : _invite,
          child: const Text('Invite'),
        ),
      ],
    );
  }
}
