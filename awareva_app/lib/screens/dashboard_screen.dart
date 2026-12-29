import 'package:material_ui/material_ui.dart';

import '../models/reminder.dart';
import '../services/auth_service.dart';
import '../services/geofence_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/design_tokens.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_state_view.dart';
import '../widgets/reminder_analytics_card.dart';
import '../widgets/responsive_container.dart';
import '../widgets/status_badge.dart';
import 'calendar_screen.dart';
import 'reminder_detail_screen.dart';
import 'reminder_form_sheet.dart';

/// Modern authenticated dashboard showing a personalized greeting, live
/// reminder summaries, quick actions, and saved reminders.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.appState,
    this.user,
    this.onExploreTopics,
    this.onLogout,
    this.referenceTime,
  });

  final AppState appState;
  final AuthUser? user;
  final VoidCallback? onExploreTopics;
  final VoidCallback? onLogout;

  /// Optional clock override for deterministic tests.
  final DateTime? referenceTime;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  ReminderStatus? _selectedStatus;
  GeofenceReadiness? _readiness;

  @override
  void initState() {
    super.initState();
    _checkGeofenceReadiness();
  }

  Future<void> _checkGeofenceReadiness() async {
    final readiness = await widget.appState.geofenceService.checkReadiness();
    if (!mounted) {
      return;
    }
    setState(() => _readiness = readiness);
  }

  DateTime get _now => widget.referenceTime ?? DateTime.now();

  String get _greeting {
    final hour = _now.hour;
    if (hour < 12) {
      return 'Good morning';
    }
    if (hour < 17) {
      return 'Good afternoon';
    }
    return 'Good evening';
  }

  String get _displayName {
    final name = widget.user?.displayName?.trim();
    if (name != null && name.isNotEmpty) {
      return name;
    }
    final email = widget.user?.email.trim();
    if (email != null && email.isNotEmpty) {
      return email.split('@').first;
    }
    return 'there';
  }

  Future<void> _openCreateReminderSheet() async {
    final created = await showReminderFormSheet(
      context,
      savedPlaces: widget.appState.savedPlaces,
      categories: widget.appState.allCategories,
    );
    if (created != null) {
      await widget.appState.addReminder(created);
    }
  }

  void _openReminderDetail(Reminder reminder) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ReminderDetailScreen(
          reminderId: reminder.id,
          appState: widget.appState,
          referenceTime: widget.referenceTime,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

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
        title: Row(
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.all(Radius.circular(8)),
              child: Image.asset(
                'assets/branding/remindmethere_logo.png',
                width: 28,
                height: 28,
                fit: BoxFit.cover,
                semanticLabel: 'RemindMeThere logo',
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            const Text('Dashboard'),
          ],
        ),
        actions: [
          if (widget.onExploreTopics != null)
            IconButton(
              tooltip: 'Explore Topics',
              onPressed: widget.onExploreTopics,
              icon: const Icon(Icons.menu_book_outlined),
            ),
          if (widget.onLogout != null)
            IconButton(
              tooltip: 'Sign out',
              onPressed: widget.onLogout,
              icon: const Icon(Icons.logout),
            ),
        ],
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: widget.appState,
          builder: (context, _) {
            final now = _now;
            final all = widget.appState.reminders;
            final upcoming = widget.appState.remindersByStatus(
              ReminderStatus.upcoming,
              referenceTime: now,
            );
            final completed = widget.appState.remindersByStatus(
              ReminderStatus.completed,
              referenceTime: now,
            );
            final pending = widget.appState.remindersByStatus(
              ReminderStatus.pending,
              referenceTime: now,
            );
            final overdue = widget.appState.remindersByStatus(
              ReminderStatus.overdue,
              referenceTime: now,
            );

            final visible = _selectedStatus == null
                ? all
                : widget.appState.remindersByStatus(
                    _selectedStatus!,
                    referenceTime: now,
                  );

            final width = MediaQuery.sizeOf(context).width;
            final isWide =
                ResponsiveContainer.classify(width) != ScreenSizeClass.compact;
            final activeCount = upcoming.length + pending.length + overdue.length;

            return ResponsiveContainer(
              maxWidth: AppBreakpoints.maxGridWidth,
              padding: EdgeInsets.zero,
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  ResponsiveContainer.horizontalPaddingFor(width),
                  AppSpacing.lg,
                  ResponsiveContainer.horizontalPaddingFor(width),
                  AppSpacing.xxl,
                ),
                children: [
                  _GreetingBanner(
                    greeting: _greeting,
                    name: _displayName,
                    activeCount: activeCount,
                    overdueCount: overdue.length,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  if (all.any((r) => r.hasLocationTrigger && !r.isCompleted) &&
                      _readiness != null &&
                      !_readiness!.isReady) ...[
                    _GeofenceReadinessBanner(
                      readiness: _readiness!,
                      onGrantPermission: () async {
                        await widget.appState.geofenceService
                            .requestBackgroundPermission();
                        await _checkGeofenceReadiness();
                      },
                      onOpenBatterySettings: () async {
                        await widget.appState.geofenceService
                            .openBatteryOptimizationSettings();
                        await _checkGeofenceReadiness();
                      },
                    ),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                  if (widget.appState.geofenceWarning != null) ...[
                    AppCard(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      borderColor:
                          theme.colorScheme.error.withValues(alpha: 0.45),
                      backgroundColor:
                          theme.colorScheme.error.withValues(alpha: 0.08),
                      child: Text(
                        widget.appState.geofenceWarning!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                  _SummaryGrid(
                    isWide: isWide,
                    upcomingCount: upcoming.length,
                    completedCount: completed.length,
                    pendingCount: pending.length,
                    overdueCount: overdue.length,
                    selectedStatus: _selectedStatus,
                    onSelectStatus: (status) {
                      setState(() {
                        _selectedStatus =
                            _selectedStatus == status ? null : status;
                      });
                    },
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      AppButton(
                        label: 'New Reminder',
                        icon: Icons.add_location_alt_outlined,
                        onPressed: _openCreateReminderSheet,
                      ),
                      AppButton(
                        label: 'Calendar',
                        icon: Icons.calendar_month_outlined,
                        variant: AppButtonVariant.outline,
                        onPressed: () => Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                CalendarScreen(appState: widget.appState),
                          ),
                        ),
                      ),
                      if (widget.onExploreTopics != null)
                        AppButton(
                          label: 'Explore Topics',
                          icon: Icons.menu_book_outlined,
                          variant: AppButtonVariant.outline,
                          onPressed: widget.onExploreTopics,
                        ),
                      if (_selectedStatus != null)
                        AppButton(
                          label: 'Show all',
                          icon: Icons.filter_alt_off_outlined,
                          variant: AppButtonVariant.outline,
                          onPressed: () =>
                              setState(() => _selectedStatus = null),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Row(
                    children: [
                      Text(
                        _selectedStatus == null
                            ? 'All reminders'
                            : '${_selectedStatus!.label} reminders',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        '(${visible.length})',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (visible.isEmpty)
                    AppEmptyState(
                      icon: Icons.notifications_none_outlined,
                      title: all.isEmpty
                          ? 'No reminders saved yet'
                          : 'No ${_selectedStatus?.label.toLowerCase() ?? ''} reminders',
                      message: all.isEmpty
                          ? 'Create a location reminder to get started.'
                          : 'Try another summary filter or add a new reminder.',
                      actionLabel: all.isEmpty
                          ? 'Create reminder'
                          : 'Show all reminders',
                      onAction: all.isEmpty
                          ? _openCreateReminderSheet
                          : () => setState(() => _selectedStatus = null),
                    )
                  else
                    for (final reminder in visible) ...[
                      _ReminderTile(
                        reminder: reminder,
                        status: reminder.statusAt(now),
                        onTap: () => _openReminderDetail(reminder),
                        onToggle: () => widget.appState
                            .toggleReminderCompleted(reminder.id),
                        onDelete: () =>
                            widget.appState.deleteReminder(reminder.id),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                  const SizedBox(height: AppSpacing.md),
                  ReminderAnalyticsCard(
                    reminders: all,
                    referenceTime: now,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _GeofenceReadinessBanner extends StatelessWidget {
  const _GeofenceReadinessBanner({
    required this.readiness,
    required this.onGrantPermission,
    required this.onOpenBatterySettings,
  });

  final GeofenceReadiness readiness;
  final VoidCallback onGrantPermission;
  final VoidCallback onOpenBatterySettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      borderColor: AppColors.warning.withValues(alpha: 0.45),
      backgroundColor: AppColors.warning.withValues(alpha: 0.08),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.battery_alert_outlined, color: AppColors.warning),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Background geofence setup needed',
                  style: theme.textTheme.titleSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            !readiness.hasBackgroundPermission
                ? 'Allow "All the time" location access so arrival and departure reminders fire in the background.'
                : 'Disable battery optimization for Awareva so Android does not delay background geofence triggers.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              if (!readiness.hasBackgroundPermission)
                AppButton(
                  label: 'Allow background location',
                  variant: AppButtonVariant.outline,
                  onPressed: onGrantPermission,
                ),
              if (!readiness.isIgnoringBatteryOptimizations)
                AppButton(
                  label: 'Battery settings',
                  variant: AppButtonVariant.outline,
                  onPressed: onOpenBatterySettings,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GreetingBanner extends StatelessWidget {
  const _GreetingBanner({
    required this.greeting,
    required this.name,
    required this.activeCount,
    required this.overdueCount,
  });

  final String greeting;
  final String name;
  final int activeCount;
  final int overdueCount;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final subtitle = activeCount == 0
        ? 'You are all caught up. Add a location reminder anytime.'
        : overdueCount > 0
            ? '$activeCount active reminders · $overdueCount overdue'
            : '$activeCount active reminders waiting for you';

    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(AppRadii.xl)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.brandIndigoDeep,
            AppColors.brandPrimary,
            AppColors.brandViolet,
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$greeting, $name',
            style: textTheme.headlineSmall?.copyWith(color: Colors.white),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            subtitle,
            style: textTheme.bodyMedium?.copyWith(
              color: AppColors.brandLavender,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryGrid extends StatelessWidget {
  const _SummaryGrid({
    required this.isWide,
    required this.upcomingCount,
    required this.completedCount,
    required this.pendingCount,
    required this.overdueCount,
    required this.selectedStatus,
    required this.onSelectStatus,
  });

  final bool isWide;
  final int upcomingCount;
  final int completedCount;
  final int pendingCount;
  final int overdueCount;
  final ReminderStatus? selectedStatus;
  final ValueChanged<ReminderStatus> onSelectStatus;

  @override
  Widget build(BuildContext context) {
    final items = [
      (
        status: ReminderStatus.upcoming,
        count: upcomingCount,
        color: AppColors.info,
        icon: Icons.event_available_outlined,
      ),
      (
        status: ReminderStatus.completed,
        count: completedCount,
        color: AppColors.success,
        icon: Icons.check_circle_outline,
      ),
      (
        status: ReminderStatus.pending,
        count: pendingCount,
        color: AppColors.warning,
        icon: Icons.timelapse,
      ),
      (
        status: ReminderStatus.overdue,
        count: overdueCount,
        color: AppColors.danger,
        icon: Icons.warning_amber_rounded,
      ),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: isWide ? 4 : 2,
        mainAxisSpacing: AppSpacing.md,
        crossAxisSpacing: AppSpacing.md,
        mainAxisExtent: 108,
      ),
      itemBuilder: (context, index) {
        final item = items[index];
        final isSelected = selectedStatus == item.status;
        return Semantics(
          button: true,
          selected: isSelected,
          label: '${item.status.label} reminders: ${item.count}',
          child: AppCard(
            onTap: () => onSelectStatus(item.status),
          padding: const EdgeInsets.all(AppSpacing.md),
          borderColor: isSelected ? item.color : null,
          backgroundColor:
              isSelected ? item.color.withValues(alpha: 0.08) : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    item.status.label,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  Icon(item.icon, size: 20, color: item.color),
                ],
              ),
              Text(
                '${item.count}',
                key: Key('summary-count-${item.status.name}'),
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: item.color,
                    ),
              ),
            ],
          ),
        ),
        );
      },
    );
  }
}

class _ReminderTile extends StatelessWidget {
  const _ReminderTile({
    required this.reminder,
    required this.status,
    required this.onTap,
    required this.onToggle,
    required this.onDelete,
  });

  final Reminder reminder;
  final ReminderStatus status;
  final VoidCallback onTap;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  Color get _statusColor {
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

  IconData get _statusIcon {
    switch (status) {
      case ReminderStatus.upcoming:
        return Icons.event_available_outlined;
      case ReminderStatus.completed:
        return Icons.check_circle_outline;
      case ReminderStatus.pending:
        return Icons.timelapse;
      case ReminderStatus.overdue:
        return Icons.warning_amber_rounded;
    }
  }

  String _formatDue(DateTime due) {
    final month = due.month.toString().padLeft(2, '0');
    final day = due.day.toString().padLeft(2, '0');
    final hour = due.hour.toString().padLeft(2, '0');
    final minute = due.minute.toString().padLeft(2, '0');
    return '${due.year}-$month-$day $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(
            value: reminder.isCompleted,
            onChanged: (_) => onToggle(),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        reminder.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          decoration: reminder.isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    StatusBadge(
                      label: status.label,
                      color: _statusColor,
                      icon: _statusIcon,
                    ),
                  ],
                ),
                if (reminder.locationName.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: [
                      Icon(
                        Icons.location_on_outlined,
                        size: 15,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          reminder.locationName,
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ],
                if (reminder.dueAt != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: [
                      Icon(
                        Icons.schedule,
                        size: 15,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        _formatDue(reminder.dueAt!),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ],
                if (reminder.notes.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    reminder.notes,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '${reminder.category} · ${reminder.priority.label} priority',
                  style: theme.textTheme.labelSmall,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Delete reminder',
            onPressed: onDelete,
            icon: Icon(
              Icons.delete_outline,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
