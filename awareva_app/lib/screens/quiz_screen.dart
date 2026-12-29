import 'package:material_ui/material_ui.dart';

import '../models/topic.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';

/// Quiz entry screen for a [Topic].
///
/// The full question flow is added in a later step; this screen currently
/// shows the topic, best score and a placeholder message.
class QuizScreen extends StatelessWidget {
  const QuizScreen({super.key, required this.topic, required this.appState});

  final Topic topic;
  final AppState appState;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text('Quiz · ${topic.title}')),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.quiz_outlined,
                  size: 56,
                  color: AppColors.teal,
                ),
                const SizedBox(height: 16),
                Text(
                  'Test your knowledge',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  topic.title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 24),
                ListenableBuilder(
                  listenable: appState,
                  builder: (context, _) => Text(
                    'Best score: ${appState.getBestScore(topic.id)}',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
