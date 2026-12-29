import 'package:material_ui/material_ui.dart';

import '../models/topic.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/design_tokens.dart';
import '../utils/progress_helpers.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/responsive_container.dart';

/// Final summary shown after the last quiz question.
class QuizResultScreen extends StatelessWidget {
  const QuizResultScreen({
    super.key,
    required this.topic,
    required this.appState,
    required this.score,
    required this.total,
    required this.onRetry,
    required this.onBack,
    this.isNewBest = false,
  });

  final Topic topic;
  final AppState appState;
  final int score;
  final int total;
  final VoidCallback onRetry;
  final VoidCallback onBack;

  /// Whether this attempt set a new personal best.
  final bool isNewBest;

  /// Encouragement based on the achieved percentage.
  static String messageFor(int percentage) {
    if (percentage >= 80) {
      return 'Outstanding! You have a strong grasp of this topic.';
    }
    if (percentage >= 50) {
      return 'Good job! Review the key points and aim for a perfect score.';
    }
    return 'Keep going! Read the topic again and retake the quiz.';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final percentage = ProgressHelpers.getQuizPercentage(score, total);
    final message = messageFor(percentage);

    return ResponsiveContainer(
      padding: EdgeInsets.zero,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          ResponsiveContainer.horizontalPaddingFor(
            MediaQuery.sizeOf(context).width,
          ),
          AppSpacing.xxl,
          ResponsiveContainer.horizontalPaddingFor(
            MediaQuery.sizeOf(context).width,
          ),
          AppSpacing.xxl,
        ),
        children: [
        const Icon(
          Icons.emoji_events_outlined,
          size: 72,
          color: AppColors.gold,
        ),
        const SizedBox(height: 16),
        Text(
          'Quiz complete',
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          topic.title,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        AppCard(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.lg,
          ),
          child: Column(
            children: [
              Text(
                'Your score',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                ProgressHelpers.formatScore(score, total),
                key: const Key('quiz-results-score'),
                style: theme.textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.teal,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$percentage%',
                key: const Key('quiz-results-percentage'),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (isNewBest) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.18),
                    borderRadius: const BorderRadius.all(Radius.circular(999)),
                  ),
                  child: Text(
                    'New best score!',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: AppColors.gold,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
              ),
              const SizedBox(height: 14),
              ListenableBuilder(
                listenable: appState,
                builder: (context, _) => Text(
                  'Best score: ${ProgressHelpers.formatScore(appState.getBestScore(topic.id), total)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        AppButton(
          label: 'Retry quiz',
          icon: Icons.replay,
          expanded: true,
          onPressed: onRetry,
        ),
        const SizedBox(height: 12),
        AppButton(
          label: 'Back to topic',
          icon: Icons.arrow_back,
          variant: AppButtonVariant.outline,
          expanded: true,
          onPressed: onBack,
        ),
        ],
      ),
    );
  }
}
