import 'package:material_ui/material_ui.dart';

import '../models/reminder.dart';
import '../theme/app_theme.dart';
import '../theme/design_tokens.dart';
import '../utils/analytics_helpers.dart';
import 'app_card.dart';
import 'app_state_view.dart';

enum AnalyticsPeriod { weekly, monthly }

/// Accessible analytics card showing accurate reminder counts and a simple
/// weekly/monthly bar chart computed from saved [Reminder] records.
class ReminderAnalyticsCard extends StatefulWidget {
  const ReminderAnalyticsCard({
    super.key,
    required this.reminders,
    this.referenceTime,
  });

  final List<Reminder> reminders;
  final DateTime? referenceTime;

  @override
  State<ReminderAnalyticsCard> createState() => _ReminderAnalyticsCardState();
}

class _ReminderAnalyticsCardState extends State<ReminderAnalyticsCard> {
  AnalyticsPeriod _period = AnalyticsPeriod.weekly;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final summary = AnalyticsHelpers.compute(
      widget.reminders,
      now: widget.referenceTime,
    );
    final buckets = _period == AnalyticsPeriod.weekly
        ? summary.weeklyBuckets
        : summary.monthlyBuckets;
    final maxCount = buckets.fold<int>(
      1,
      (prev, b) => b.totalCount > prev ? b.totalCount : prev,
    );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Reminder insights', style: theme.textTheme.titleMedium),
                  Text(
                    '${summary.total} total · ${summary.completionRatePercent}% completed',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
              Wrap(
                spacing: AppSpacing.xs,
                children: [
                  ChoiceChip(
                    label: const Text('Weekly'),
                    selected: _period == AnalyticsPeriod.weekly,
                    onSelected: (_) =>
                        setState(() => _period = AnalyticsPeriod.weekly),
                  ),
                  ChoiceChip(
                    label: const Text('Monthly'),
                    selected: _period == AnalyticsPeriod.monthly,
                    onSelected: (_) =>
                        setState(() => _period = AnalyticsPeriod.monthly),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          if (summary.total == 0)
            const AppEmptyState(
              icon: Icons.bar_chart_outlined,
              title: 'No reminder activity yet',
              message:
                  'Create reminders to see your weekly and monthly completion trends.',
            )
          else
            Semantics(
              label:
                  '${_period == AnalyticsPeriod.weekly ? 'Weekly' : 'Monthly'} reminder chart: ${summary.completed} completed of ${summary.total} total reminders',
              child: SizedBox(
                height: 140,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final bucket in buckets)
                      Expanded(
                        child: Semantics(
                          label:
                              '${bucket.label}: ${bucket.totalCount} reminders, ${bucket.completedCount} completed',
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(
                                  '${bucket.totalCount}',
                                  style: theme.textTheme.labelSmall,
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Flexible(
                                  child: FractionallySizedBox(
                                    heightFactor: bucket.totalCount == 0
                                        ? 0.08
                                        : (bucket.totalCount / maxCount)
                                            .clamp(0.15, 1.0),
                                    child: Container(
                                      width: 20,
                                      decoration: BoxDecoration(
                                        color: bucket.totalCount == 0
                                            ? theme.colorScheme.outlineVariant
                                            : AppColors.brandPrimary,
                                        borderRadius: const BorderRadius.all(
                                          Radius.circular(AppRadii.sm),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  bucket.label,
                                  style: theme.textTheme.labelSmall,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
