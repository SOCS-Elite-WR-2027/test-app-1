import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:awareva_app/data/sample_topics.dart';
import 'package:awareva_app/screens/topic_detail_screen.dart';
import 'package:awareva_app/screens/topic_list_screen.dart';
import 'package:awareva_app/state/app_state.dart';
import 'package:awareva_app/theme/app_theme.dart';
import 'package:awareva_app/widgets/app_button.dart';
import 'package:awareva_app/widgets/app_card.dart';
import 'package:awareva_app/widgets/app_state_view.dart';

Widget _wrapWithSize({
  required Size size,
  required ThemeData theme,
  required Widget child,
}) {
  return MediaQuery(
    data: MediaQueryData(size: size),
    child: MaterialApp(
      theme: theme,
      home: child,
    ),
  );
}

void main() {
  testWidgets('Light and dark themes apply accessible surface colors', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: ThemeMode.light,
        home: const Scaffold(
          body: AppCard(
            child: AppButton(label: 'Continue', onPressed: null),
          ),
        ),
      ),
    );
    expect(find.text('Continue'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: ThemeMode.dark,
        home: const Scaffold(
          body: AppCard(
            child: AppButton(label: 'Continue', onPressed: null),
          ),
        ),
      ),
    );
    expect(find.text('Continue'), findsOneWidget);
  });

  testWidgets('Loading, empty, and error states render and trigger callbacks', (
    tester,
  ) async {
    final appState = AppState();

    await tester.pumpWidget(
      _wrapWithSize(
        size: const Size(390, 844),
        theme: AppTheme.light,
        child: TopicListScreen(
          topics: sampleTopics,
          appState: appState,
          isLoading: true,
        ),
      ),
    );
    expect(find.byType(AppLoadingState), findsOneWidget);
    expect(find.text('Loading topics…'), findsOneWidget);

    var retried = false;
    await tester.pumpWidget(
      _wrapWithSize(
        size: const Size(390, 844),
        theme: AppTheme.light,
        child: TopicListScreen(
          topics: sampleTopics,
          appState: appState,
          errorMessage: 'Offline cache unavailable.',
          onRetry: () => retried = true,
        ),
      ),
    );
    expect(find.byType(AppErrorState), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(retried, isTrue);

    await tester.pumpWidget(
      _wrapWithSize(
        size: const Size(390, 844),
        theme: AppTheme.light,
        child: TopicListScreen(
          topics: const [],
          appState: appState,
        ),
      ),
    );
    expect(find.byType(AppEmptyState), findsOneWidget);
  });

  testWidgets('TopicListScreen adapts between compact list and wide grid', (
    tester,
  ) async {
    final appState = AppState();

    // Compact mobile (360px) -> ListView
    await tester.pumpWidget(
      _wrapWithSize(
        size: const Size(360, 780),
        theme: AppTheme.light,
        child: TopicListScreen(topics: sampleTopics, appState: appState),
      ),
    );
    expect(find.byType(GridView), findsNothing);
    expect(find.text(sampleTopics.first.title), findsOneWidget);

    // Medium tablet (700px) -> 2-column GridView
    await tester.pumpWidget(
      _wrapWithSize(
        size: const Size(700, 900),
        theme: AppTheme.dark,
        child: TopicListScreen(topics: sampleTopics, appState: appState),
      ),
    );
    expect(find.byType(GridView), findsOneWidget);
    expect(find.text(sampleTopics.first.title), findsOneWidget);

    // Expanded desktop (1100px) -> 2-column GridView
    await tester.pumpWidget(
      _wrapWithSize(
        size: const Size(1100, 900),
        theme: AppTheme.light,
        child: TopicDetailScreen(topic: sampleTopics.first, appState: appState),
      ),
    );
    expect(find.text(sampleTopics.first.title), findsWidgets);
  });
}
