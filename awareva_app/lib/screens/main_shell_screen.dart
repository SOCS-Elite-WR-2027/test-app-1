import 'package:material_ui/material_ui.dart';

import '../models/reminder.dart';
import '../services/auth_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/design_tokens.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_state_view.dart';
import '../widgets/app_text_input.dart';
import '../widgets/responsive_container.dart';
import '../widgets/status_badge.dart';
import 'dashboard_screen.dart';
import 'reminder_detail_screen.dart';
import 'reminder_form_sheet.dart';

/// Main authenticated navigation shell with 5 tabs:
/// Dashboard, Reminders, Map, Shared, and Profile.
///
/// Uses [IndexedStack] to preserve scroll/filter state across tab switches and
/// [PopScope] so Android back returns to Dashboard before exiting.
class MainShellScreen extends StatefulWidget {
  const MainShellScreen({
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
  final DateTime? referenceTime;

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _selectedIndex = 0;

  void _selectTab(int index) {
    if (index == _selectedIndex) {
      return;
    }
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _selectedIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectedIndex != 0) {
          setState(() => _selectedIndex = 0);
        }
      },
      child: Scaffold(
        body: IndexedStack(
          index: _selectedIndex,
          children: [
            DashboardScreen(
              appState: widget.appState,
              user: widget.user,
              onExploreTopics: widget.onExploreTopics,
              onLogout: widget.onLogout,
              referenceTime: widget.referenceTime,
            ),
            _RemindersTab(
              appState: widget.appState,
              referenceTime: widget.referenceTime,
            ),
            _MapTab(
              appState: widget.appState,
              referenceTime: widget.referenceTime,
            ),
            _SharedTab(
              appState: widget.appState,
              onExploreTopics: widget.onExploreTopics,
            ),
            _ProfileTab(
              appState: widget.appState,
              user: widget.user,
              onExploreTopics: widget.onExploreTopics,
              onLogout: widget.onLogout,
            ),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: _selectTab,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard),
              label: 'Dashboard',
            ),
            NavigationDestination(
              icon: Icon(Icons.notifications_outlined),
              selectedIcon: Icon(Icons.notifications),
              label: 'Reminders',
            ),
            NavigationDestination(
              icon: Icon(Icons.map_outlined),
              selectedIcon: Icon(Icons.map),
              label: 'Map',
            ),
            NavigationDestination(
              icon: Icon(Icons.group_outlined),
              selectedIcon: Icon(Icons.group),
              label: 'Shared',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}

PreferredSizeWidget _brandedAppBar(String title) {
  return AppBar(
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
    title: Text(title),
  );
}

class _RemindersTab extends StatefulWidget {
  const _RemindersTab({
    required this.appState,
    this.referenceTime,
  });

  final AppState appState;
  final DateTime? referenceTime;

  @override
  State<_RemindersTab> createState() => _RemindersTabState();
}

class _RemindersTabState extends State<_RemindersTab> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
        title: const Text('Reminders'),
        actions: [
          IconButton(
            tooltip: 'New reminder',
            onPressed: () async {
              final created = await showReminderFormSheet(context);
              if (created != null) {
                await widget.appState.addReminder(created);
              }
            },
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: SafeArea(
        child: ResponsiveContainer(
          maxWidth: AppBreakpoints.maxGridWidth,
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  ResponsiveContainer.horizontalPaddingFor(
                    MediaQuery.sizeOf(context).width,
                  ),
                  AppSpacing.md,
                  ResponsiveContainer.horizontalPaddingFor(
                    MediaQuery.sizeOf(context).width,
                  ),
                  AppSpacing.sm,
                ),
                child: AppTextInput(
                  controller: _searchController,
                  hint: 'Search reminders or locations…',
                  prefixIcon: Icons.search,
                  onChanged: (value) => setState(() => _query = value),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                          icon: const Icon(Icons.close),
                        ),
                ),
              ),
              Expanded(
                child: ListenableBuilder(
                  listenable: widget.appState,
                  builder: (context, _) {
                    final q = _query.trim().toLowerCase();
                    final items = widget.appState.reminders.where((r) {
                      if (q.isEmpty) {
                        return true;
                      }
                      return r.title.toLowerCase().contains(q) ||
                          r.locationName.toLowerCase().contains(q) ||
                          r.notes.toLowerCase().contains(q);
                    }).toList(growable: false);

                    if (items.isEmpty) {
                      return AppEmptyState(
                        icon: Icons.notifications_none_outlined,
                        title: q.isEmpty
                            ? 'No reminders yet'
                            : 'No matching reminders',
                        message: q.isEmpty
                            ? 'Create a reminder from the Dashboard tab.'
                            : 'Try a different keyword or clear the search.',
                      );
                    }

                    final gutter = ResponsiveContainer.horizontalPaddingFor(
                      MediaQuery.sizeOf(context).width,
                    );
                    return ListView.separated(
                      padding: EdgeInsets.fromLTRB(
                        gutter,
                        AppSpacing.sm,
                        gutter,
                        AppSpacing.xxl,
                      ),
                      itemCount: items.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.md),
                      itemBuilder: (context, index) {
                        final r = items[index];
                        final status = r.statusAt(widget.referenceTime);
                        return AppCard(
                          onTap: () => Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => ReminderDetailScreen(
                                reminderId: r.id,
                                appState: widget.appState,
                                referenceTime: widget.referenceTime,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              Checkbox(
                                value: r.isCompleted,
                                onChanged: (_) => widget.appState
                                    .toggleReminderCompleted(r.id),
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      r.title,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                    Text(
                                      r.locationName.isNotEmpty
                                          ? '${r.category.label} · ${r.priority.label} · ${r.locationName}'
                                          : '${r.category.label} · ${r.priority.label} priority',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              StatusBadge(
                                label: status.label,
                                color: status == ReminderStatus.overdue
                                    ? AppColors.danger
                                    : status == ReminderStatus.completed
                                        ? AppColors.success
                                        : AppColors.info,
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MapTab extends StatelessWidget {
  const _MapTab({
    required this.appState,
    this.referenceTime,
  });

  final AppState appState;
  final DateTime? referenceTime;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: _brandedAppBar('Map'),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: appState,
          builder: (context, _) {
            final located = appState.reminders
                .where((r) => r.locationName.isNotEmpty)
                .toList(growable: false);

            if (located.isEmpty) {
              return const AppEmptyState(
                icon: Icons.location_off_outlined,
                title: 'No reminder locations pinned',
                message:
                    'Add a location when creating a reminder to see it on your map.',
              );
            }

            final gutter = ResponsiveContainer.horizontalPaddingFor(
              MediaQuery.sizeOf(context).width,
            );

            return ResponsiveContainer(
              maxWidth: AppBreakpoints.maxGridWidth,
              padding: EdgeInsets.zero,
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  gutter,
                  AppSpacing.lg,
                  gutter,
                  AppSpacing.xxl,
                ),
                children: [
                  AppCard(
                    backgroundColor:
                        AppColors.brandPrimary.withValues(alpha: 0.08),
                    borderColor:
                        AppColors.brandPrimary.withValues(alpha: 0.3),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.pin_drop_outlined,
                          color: AppColors.brandPrimary,
                          size: 28,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${located.length} pinned reminder locations',
                                style: theme.textTheme.titleMedium,
                              ),
                              Text(
                                'Active geofence spots saved offline on this device.',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  for (final r in located) ...[
                    AppCard(
                      child: Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            color: AppColors.brandViolet,
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  r.locationName,
                                  style: theme.textTheme.titleMedium,
                                ),
                                Text(
                                  r.title,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          StatusBadge(
                            label: r.statusAt(referenceTime).label,
                            color: AppColors.brandPrimary,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SharedTab extends StatelessWidget {
  const _SharedTab({
    required this.appState,
    this.onExploreTopics,
  });

  final AppState appState;
  final VoidCallback? onExploreTopics;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _brandedAppBar('Shared'),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: appState,
          builder: (context, _) {
            final bookmarkCount = appState.bookmarks.length;
            return AppEmptyState(
              icon: Icons.group_outlined,
              title: 'Shared reminders & topics',
              message: bookmarkCount == 0
                  ? 'Bookmark topics or share location reminders with family and teammates.'
                  : 'You have $bookmarkCount bookmarked awareness topics ready to review.',
              actionLabel: onExploreTopics != null ? 'Explore Topics' : null,
              onAction: onExploreTopics,
            );
          },
        ),
      ),
    );
  }
}

class _ProfileTab extends StatelessWidget {
  const _ProfileTab({
    required this.appState,
    this.user,
    this.onExploreTopics,
    this.onLogout,
  });

  final AppState appState;
  final AuthUser? user;
  final VoidCallback? onExploreTopics;
  final VoidCallback? onLogout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = user?.displayName?.trim().isNotEmpty == true
        ? user!.displayName!
        : 'RemindMeThere Member';
    final email = user?.email ?? 'Signed in';

    return Scaffold(
      appBar: _brandedAppBar('Profile'),
      body: SafeArea(
        child: ResponsiveContainer(
          maxWidth: AppBreakpoints.maxContentWidth,
          padding: EdgeInsets.zero,
          child: ListView(
            padding: EdgeInsets.all(
              ResponsiveContainer.horizontalPaddingFor(
                MediaQuery.sizeOf(context).width,
              ),
            ),
            children: [
              AppCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor:
                          AppColors.brandPrimary.withValues(alpha: 0.14),
                      child: const Icon(
                        Icons.person_outline,
                        color: AppColors.brandPrimary,
                        size: 30,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name, style: theme.textTheme.titleLarge),
                          const SizedBox(height: AppSpacing.xs),
                          Text(email, style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              ListenableBuilder(
                listenable: appState,
                builder: (context, _) => AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Saved activity',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        '${appState.reminders.length} reminders · ${appState.bookmarks.length} bookmarked topics',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (onExploreTopics != null) ...[
                const SizedBox(height: AppSpacing.lg),
                AppButton(
                  label: 'Explore Topics',
                  icon: Icons.menu_book_outlined,
                  variant: AppButtonVariant.outline,
                  expanded: true,
                  onPressed: onExploreTopics,
                ),
              ],
              if (onLogout != null) ...[
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  label: 'Sign out',
                  icon: Icons.logout,
                  variant: AppButtonVariant.danger,
                  expanded: true,
                  onPressed: onLogout,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
