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
import 'map_screen.dart';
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
            MapScreen(
              appState: widget.appState,
              referenceTime: widget.referenceTime,
            ),
            _SharedTab(
              appState: widget.appState,
              user: widget.user,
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

enum _ReminderSort {
  dueDate('Due date'),
  priority('Priority'),
  newest('Newest'),
  title('Title A–Z');

  const _ReminderSort(this.label);
  final String label;
}

enum _DateFilter {
  all('All dates'),
  today('Today'),
  next7Days('Next 7 days'),
  overdue('Overdue'),
  noDate('No due date');

  const _DateFilter(this.label);
  final String label;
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
  String? _selectedCategory;
  ReminderStatus? _selectedStatus;
  ReminderPriority? _selectedPriority;
  _DateFilter _dateFilter = _DateFilter.all;
  _ReminderSort _sort = _ReminderSort.dueDate;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearAllFilters() {
    _searchController.clear();
    setState(() {
      _query = '';
      _selectedCategory = null;
      _selectedStatus = null;
      _selectedPriority = null;
      _dateFilter = _DateFilter.all;
    });
  }

  bool get _hasActiveFilters =>
      _query.trim().isNotEmpty ||
      _selectedCategory != null ||
      _selectedStatus != null ||
      _selectedPriority != null ||
      _dateFilter != _DateFilter.all;

  bool _matchesDateFilter(Reminder r, DateTime now) {
    final due = r.dueAt;
    switch (_dateFilter) {
      case _DateFilter.all:
        return true;
      case _DateFilter.noDate:
        return due == null;
      case _DateFilter.overdue:
        return r.statusAt(now) == ReminderStatus.overdue;
      case _DateFilter.today:
        if (due == null) {
          return false;
        }
        return due.year == now.year &&
            due.month == now.month &&
            due.day == now.day;
      case _DateFilter.next7Days:
        if (due == null) {
          return false;
        }
        final startOfToday = DateTime(now.year, now.month, now.day);
        final endWindow = startOfToday.add(const Duration(days: 8));
        return !due.isBefore(startOfToday) && due.isBefore(endWindow);
    }
  }

  int _priorityRank(ReminderPriority p) {
    switch (p) {
      case ReminderPriority.high:
        return 0;
      case ReminderPriority.medium:
        return 1;
      case ReminderPriority.low:
        return 2;
    }
  }

  List<Reminder> _filterAndSort(List<Reminder> source, DateTime now) {
    final q = _query.trim().toLowerCase();
    final filtered = source.where((r) {
      if (_selectedCategory != null && r.category != _selectedCategory) {
        return false;
      }
      if (_selectedStatus != null && r.statusAt(now) != _selectedStatus) {
        return false;
      }
      if (_selectedPriority != null && r.priority != _selectedPriority) {
        return false;
      }
      if (!_matchesDateFilter(r, now)) {
        return false;
      }
      if (q.isEmpty) {
        return true;
      }
      return r.title.toLowerCase().contains(q) ||
          r.notes.toLowerCase().contains(q) ||
          r.category.toLowerCase().contains(q) ||
          r.locationName.toLowerCase().contains(q);
    }).toList();

    filtered.sort((a, b) {
      switch (_sort) {
        case _ReminderSort.dueDate:
          if (a.dueAt == null && b.dueAt == null) {
            return b.createdAt.compareTo(a.createdAt);
          }
          if (a.dueAt == null) {
            return 1;
          }
          if (b.dueAt == null) {
            return -1;
          }
          return a.dueAt!.compareTo(b.dueAt!);
        case _ReminderSort.priority:
          final cmp = _priorityRank(a.priority).compareTo(_priorityRank(b.priority));
          if (cmp != 0) {
            return cmp;
          }
          return b.createdAt.compareTo(a.createdAt);
        case _ReminderSort.newest:
          return b.createdAt.compareTo(a.createdAt);
        case _ReminderSort.title:
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      }
    });

    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.referenceTime ?? DateTime.now();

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
          PopupMenuButton<_ReminderSort>(
            tooltip: 'Sort reminders',
            icon: const Icon(Icons.sort),
            initialValue: _sort,
            onSelected: (value) => setState(() => _sort = value),
            itemBuilder: (_) => [
              for (final s in _ReminderSort.values)
                PopupMenuItem<_ReminderSort>(
                  value: s,
                  child: Row(
                    children: [
                      if (_sort == s)
                        const Icon(Icons.check, size: 18)
                      else
                        const SizedBox(width: 18),
                      const SizedBox(width: 8),
                      Text(s.label),
                    ],
                  ),
                ),
            ],
          ),
          IconButton(
            tooltip: 'New reminder',
            onPressed: () async {
              final created = await showReminderFormSheet(
                context,
                savedPlaces: widget.appState.savedPlaces,
                categories: widget.appState.allCategories,
              );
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
          child: ListenableBuilder(
            listenable: widget.appState,
            builder: (context, _) {
              final gutter = ResponsiveContainer.horizontalPaddingFor(
                MediaQuery.sizeOf(context).width,
              );
              final categories = widget.appState.allCategories;
              final items = _filterAndSort(widget.appState.reminders, now);

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      gutter,
                      AppSpacing.md,
                      gutter,
                      AppSpacing.sm,
                    ),
                    child: AppTextInput(
                      controller: _searchController,
                      hint: 'Search reminders, categories, places…',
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
                  SizedBox(
                    height: 44,
                    child: ListView(
                      key: const Key('reminders-category-bar'),
                      scrollDirection: Axis.horizontal,
                      padding: EdgeInsets.symmetric(horizontal: gutter),
                      children: [
                        ChoiceChip(
                          label: const Text('All'),
                          selected: _selectedCategory == null,
                          onSelected: (_) =>
                              setState(() => _selectedCategory = null),
                        ),
                        for (final cat in categories) ...[
                          const SizedBox(width: AppSpacing.xs),
                          ChoiceChip(
                            label: Text(cat),
                            selected: _selectedCategory == cat,
                            onSelected: (_) => setState(() {
                              _selectedCategory =
                                  _selectedCategory == cat ? null : cat;
                            }),
                          ),
                        ],
                      ],
                    ),
                  ),
                  SizedBox(
                    height: 44,
                    child: ListView(
                      key: const Key('reminders-filter-bar'),
                      scrollDirection: Axis.horizontal,
                      padding: EdgeInsets.symmetric(horizontal: gutter),
                      children: [
                        for (final status in ReminderStatus.values) ...[
                          FilterChip(
                            label: Text(status.label),
                            selected: _selectedStatus == status,
                            onSelected: (_) => setState(() {
                              _selectedStatus =
                                  _selectedStatus == status ? null : status;
                            }),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                        ],
                        for (final priority in ReminderPriority.values) ...[
                          FilterChip(
                            label: Text('${priority.label} priority'),
                            selected: _selectedPriority == priority,
                            onSelected: (_) => setState(() {
                              _selectedPriority = _selectedPriority == priority
                                  ? null
                                  : priority;
                            }),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                        ],
                        PopupMenuButton<_DateFilter>(
                          tooltip: 'Filter by date',
                          initialValue: _dateFilter,
                          onSelected: (value) =>
                              setState(() => _dateFilter = value),
                          itemBuilder: (_) => [
                            for (final df in _DateFilter.values)
                              PopupMenuItem<_DateFilter>(
                                value: df,
                                child: Text(df.label),
                              ),
                          ],
                          child: Chip(
                            avatar: const Icon(Icons.date_range, size: 16),
                            label: Text(_dateFilter.label),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: items.isEmpty
                        ? AppEmptyState(
                            icon: Icons.notifications_none_outlined,
                            title: _hasActiveFilters
                                ? 'No matching reminders'
                                : 'No reminders yet',
                            message: _hasActiveFilters
                                ? 'Try clearing filters or searching another term.'
                                : 'Create a reminder from the Dashboard or tap + above.',
                            actionLabel:
                                _hasActiveFilters ? 'Clear filters' : null,
                            onAction:
                                _hasActiveFilters ? _clearAllFilters : null,
                          )
                        : ListView.separated(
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
                              final status = r.statusAt(now);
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
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            r.title,
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium,
                                          ),
                                          Text(
                                            r.locationName.isNotEmpty
                                                ? '${r.category} · ${r.priority.label} · ${r.locationName}'
                                                : '${r.category} · ${r.priority.label} priority',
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
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SharedTab extends StatelessWidget {
  const _SharedTab({
    required this.appState,
    this.user,
    this.onExploreTopics,
  });

  final AppState appState;
  final AuthUser? user;
  final VoidCallback? onExploreTopics;

  @override
  Widget build(BuildContext context) {
    final gutter = ResponsiveContainer.horizontalPaddingFor(
      MediaQuery.sizeOf(context).width,
    );

    return Scaffold(
      appBar: _brandedAppBar('Shared'),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: appState,
          builder: (context, _) {
            final shared = appState.reminders
                .where((r) => r.sharedWithEmails.isNotEmpty)
                .toList(growable: false);

            if (shared.isEmpty) {
              return AppEmptyState(
                icon: Icons.group_outlined,
                title: 'Shared reminders & topics',
                message:
                    'Invite another registered user from any reminder detail screen to collaborate.',
                actionLabel: onExploreTopics != null ? 'Explore Topics' : null,
                onAction: onExploreTopics,
              );
            }

            return ResponsiveContainer(
              maxWidth: AppBreakpoints.maxGridWidth,
              padding: EdgeInsets.zero,
              child: ListView.separated(
                padding: EdgeInsets.fromLTRB(
                  gutter,
                  AppSpacing.lg,
                  gutter,
                  AppSpacing.xxl,
                ),
                itemCount: shared.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.md),
                itemBuilder: (context, index) {
                  final r = shared[index];
                  return AppCard(
                    onTap: () => Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (_) => ReminderDetailScreen(
                          reminderId: r.id,
                          appState: appState,
                          currentUser: user,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.group_outlined,
                          color: AppColors.brandPrimary,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                r.title,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                'Shared with ${r.sharedWithEmails.join(', ')}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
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
