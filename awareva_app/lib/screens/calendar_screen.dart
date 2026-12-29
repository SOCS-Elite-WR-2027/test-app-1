import 'package:material_ui/material_ui.dart';

import '../models/reminder.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/design_tokens.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_state_view.dart';
import '../widgets/responsive_container.dart';
import '../widgets/status_badge.dart';
import 'reminder_detail_screen.dart';
import 'reminder_form_sheet.dart';

/// Monthly calendar that marks dates with saved reminders, shows the selected
/// day's reminders, and lets users create a reminder for that date.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({
    super.key,
    required this.appState,
    this.initialMonth,
  });

  final AppState appState;
  final DateTime? initialMonth;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  static const List<String> _monthNames = <String>[
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static const List<String> _weekdayLabels = <String>[
    'Sun',
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
  ];

  late DateTime _visibleMonth;
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    final base = widget.initialMonth ?? DateTime.now();
    _visibleMonth = DateTime(base.year, base.month, 1);
    _selectedDate = DateTime(base.year, base.month, base.day);
  }

  void _previousMonth() {
    setState(() {
      _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month - 1, 1);
    });
  }

  void _nextMonth() {
    setState(() {
      _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month + 1, 1);
    });
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  List<Reminder> _remindersForDay(List<Reminder> all, DateTime day) {
    return all
        .where((r) => r.dueAt != null && _isSameDay(r.dueAt!, day))
        .toList(growable: false);
  }

  Future<void> _createForSelectedDate() async {
    final created = await showReminderFormSheet(
      context,
      savedPlaces: widget.appState.savedPlaces,
      categories: widget.appState.allCategories,
      initialDate: _selectedDate,
    );
    if (created != null) {
      await widget.appState.addReminder(created);
    }
  }

  String _formatSelectedDate(DateTime d) {
    return '${_monthNames[d.month - 1]} ${d.day}, ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gutter = ResponsiveContainer.horizontalPaddingFor(
      MediaQuery.sizeOf(context).width,
    );

    final daysInMonth =
        DateTime(_visibleMonth.year, _visibleMonth.month + 1, 0).day;
    // DateTime.weekday: 1=Mon..7=Sun. Convert to 0=Sun..6=Sat.
    final leadingBlanks = _visibleMonth.weekday % 7;
    final totalCells = leadingBlanks + daysInMonth;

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
        title: const Text('Calendar'),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: widget.appState,
          builder: (context, _) {
            final all = widget.appState.reminders;
            final dayReminders = _remindersForDay(all, _selectedDate);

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
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconButton(
                              tooltip: 'Previous month',
                              onPressed: _previousMonth,
                              icon: const Icon(Icons.chevron_left),
                            ),
                            Text(
                              '${_monthNames[_visibleMonth.month - 1]} ${_visibleMonth.year}',
                              key: const Key('calendar-month-label'),
                              style: theme.textTheme.titleMedium,
                            ),
                            IconButton(
                              tooltip: 'Next month',
                              onPressed: _nextMonth,
                              icon: const Icon(Icons.chevron_right),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Row(
                          children: [
                            for (final label in _weekdayLabels)
                              Expanded(
                                child: Text(
                                  label,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.labelSmall,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: totalCells,
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 7,
                            mainAxisSpacing: 4,
                            crossAxisSpacing: 4,
                            childAspectRatio: 1,
                          ),
                          itemBuilder: (context, index) {
                            if (index < leadingBlanks) {
                              return const SizedBox.shrink();
                            }
                            final dayNumber = index - leadingBlanks + 1;
                            final cellDate = DateTime(
                              _visibleMonth.year,
                              _visibleMonth.month,
                              dayNumber,
                            );
                            final isSelected =
                                _isSameDay(cellDate, _selectedDate);
                            final hasReminders =
                                _remindersForDay(all, cellDate).isNotEmpty;

                            return InkWell(
                              key: Key('calendar-day-$dayNumber'),
                              borderRadius: const BorderRadius.all(
                                Radius.circular(AppRadii.md),
                              ),
                              onTap: () =>
                                  setState(() => _selectedDate = cellDate),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.brandPrimary
                                      : null,
                                  borderRadius: const BorderRadius.all(
                                    Radius.circular(AppRadii.md),
                                  ),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      '$dayNumber',
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                        color: isSelected
                                            ? Colors.white
                                            : theme.colorScheme.onSurface,
                                        fontWeight: isSelected || hasReminders
                                            ? FontWeight.w700
                                            : FontWeight.w400,
                                      ),
                                    ),
                                    if (hasReminders)
                                      Container(
                                        key: Key('calendar-dot-$dayNumber'),
                                        margin: const EdgeInsets.only(top: 2),
                                        width: 6,
                                        height: 6,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: isSelected
                                              ? Colors.white
                                              : AppColors.brandViolet,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          _formatSelectedDate(_selectedDate),
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      AppButton(
                        label: 'New reminder',
                        icon: Icons.add,
                        onPressed: _createForSelectedDate,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (dayReminders.isEmpty)
                    AppEmptyState(
                      icon: Icons.event_note_outlined,
                      title: 'No reminders on this date',
                      message: 'Tap New reminder to schedule one for this day.',
                    )
                  else
                    for (final r in dayReminders) ...[
                      AppCard(
                        onTap: () => Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) => ReminderDetailScreen(
                              reminderId: r.id,
                              appState: widget.appState,
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    r.title,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  Text(
                                    '${r.category} · ${r.priority.label} priority',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            StatusBadge(
                              label: r.statusAt().label,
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
