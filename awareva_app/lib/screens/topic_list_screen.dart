import 'package:material_ui/material_ui.dart';

import '../data/sample_questions.dart';
import '../models/topic.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/design_tokens.dart';
import '../utils/progress_helpers.dart';
import '../widgets/app_card.dart';
import '../widgets/app_state_view.dart';
import '../widgets/app_text_input.dart';
import '../widgets/responsive_container.dart';
import '../widgets/status_badge.dart';

/// Browse, search and filter legal awareness topics.
class TopicListScreen extends StatefulWidget {
  const TopicListScreen({
    super.key,
    required this.topics,
    required this.appState,
    this.onTopicTap,
    this.onBookmarksTap,
    this.onLogout,
    this.isLoading = false,
    this.errorMessage,
    this.onRetry,
  });

  final List<Topic> topics;
  final AppState appState;
  final ValueChanged<Topic>? onTopicTap;
  final VoidCallback? onBookmarksTap;
  final VoidCallback? onLogout;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback? onRetry;

  @override
  State<TopicListScreen> createState() => _TopicListScreenState();
}

class _TopicListScreenState extends State<TopicListScreen> {
  final TextEditingController _searchController = TextEditingController();

  String _query = '';
  String _selectedCategory = _allCategory;

  static const String _allCategory = 'All';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<String> get _categories {
    final categories = <String>{_allCategory};
    for (final topic in widget.topics) {
      categories.add(topic.category);
    }
    return categories.toList();
  }

  List<Topic> get _visibleTopics {
    final query = _query.trim().toLowerCase();
    return widget.topics.where((topic) {
      final matchesCategory = _selectedCategory == _allCategory ||
          topic.category == _selectedCategory;
      if (!matchesCategory) {
        return false;
      }
      if (query.isEmpty) {
        return true;
      }
      return topic.title.toLowerCase().contains(query) ||
          topic.summary.toLowerCase().contains(query) ||
          topic.category.toLowerCase().contains(query);
    }).toList();
  }

  int _questionCountFor(String topicId) {
    return sampleQuestions.where((q) => q.topicId == topicId).length;
  }

  void _onSearchChanged(String value) {
    setState(() => _query = value);
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _query = '');
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _query = '';
      _selectedCategory = _allCategory;
    });
  }

  bool get _hasActiveFilters =>
      _query.trim().isNotEmpty || _selectedCategory != _allCategory;

  @override
  Widget build(BuildContext context) {
    final categories = _categories;
    final visibleTopics = _visibleTopics;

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
            const SizedBox(width: 10),
            const Text('Topics'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Bookmarks',
            onPressed: widget.onBookmarksTap,
            icon: const Icon(Icons.bookmarks_outlined),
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
        child: ResponsiveContainer(
          maxWidth: AppBreakpoints.maxGridWidth,
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
                  hint: 'Search topics, rights, laws…',
                  prefixIcon: Icons.search,
                  textInputAction: TextInputAction.search,
                  onChanged: _onSearchChanged,
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: _clearSearch,
                          icon: const Icon(Icons.close),
                        ),
                ),
              ),
              SizedBox(
                height: 48,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsets.symmetric(
                    horizontal: ResponsiveContainer.horizontalPaddingFor(
                      MediaQuery.sizeOf(context).width,
                    ),
                  ),
                  itemCount: categories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
                  itemBuilder: (context, index) {
                    final category = categories[index];
                    final selected = category == _selectedCategory;
                    return ChoiceChip(
                      label: Text(category),
                      selected: selected,
                      onSelected: (_) =>
                          setState(() => _selectedCategory = category),
                      selectedColor:
                          AppColors.brandPrimary.withValues(alpha: 0.18),
                      labelStyle: TextStyle(
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Expanded(
                child: ListenableBuilder(
                  listenable: widget.appState,
                  builder: (context, _) {
                    if (widget.isLoading) {
                      return const AppLoadingState(
                        message: 'Loading topics…',
                      );
                    }
                    if (widget.errorMessage != null) {
                      return AppErrorState(
                        message: widget.errorMessage!,
                        onRetry: widget.onRetry,
                      );
                    }
                    if (visibleTopics.isEmpty) {
                      return AppEmptyState(
                        icon: Icons.search_off,
                        title: _query.trim().isEmpty
                            ? 'No topics in this category yet'
                            : 'No topics match "${_query.trim()}"',
                        message: _hasActiveFilters
                            ? 'Try another search term or reset your filters.'
                            : null,
                        actionLabel: _hasActiveFilters ? 'Clear filters' : null,
                        onAction: _hasActiveFilters ? _clearFilters : null,
                      );
                    }

                    final width = MediaQuery.sizeOf(context).width;
                    final gutter =
                        ResponsiveContainer.horizontalPaddingFor(width);
                    final isWide =
                        ResponsiveContainer.classify(width) !=
                        ScreenSizeClass.compact;

                    return Column(
                      children: [
                        if (widget.appState.lastSaveError != null)
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              gutter,
                              AppSpacing.sm,
                              gutter,
                              0,
                            ),
                            child: _SaveWarningBanner(
                              message: widget.appState.lastSaveError!,
                            ),
                          ),
                        Expanded(
                          child: isWide
                              ? GridView.builder(
                                  padding: EdgeInsets.fromLTRB(
                                    gutter,
                                    AppSpacing.sm,
                                    gutter,
                                    AppSpacing.xl,
                                  ),
                                  gridDelegate:
                                      const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2,
                                    mainAxisSpacing: AppSpacing.md,
                                    crossAxisSpacing: AppSpacing.md,
                                    mainAxisExtent: 176,
                                  ),
                                  itemCount: visibleTopics.length,
                                  itemBuilder: (context, index) {
                                    final topic = visibleTopics[index];
                                    return _TopicCard(
                                      topic: topic,
                                      bookmarked: widget.appState
                                          .isBookmarked(topic.id),
                                      status: ProgressHelpers.getTopicStatus(
                                        bestScore: widget.appState
                                            .getBestScore(topic.id),
                                        totalQuestions:
                                            _questionCountFor(topic.id),
                                      ),
                                      onTap: () =>
                                          widget.onTopicTap?.call(topic),
                                      onToggleBookmark: () => widget.appState
                                          .toggleBookmark(topic.id),
                                    );
                                  },
                                )
                              : ListView.separated(
                                  padding: EdgeInsets.fromLTRB(
                                    gutter,
                                    AppSpacing.sm,
                                    gutter,
                                    AppSpacing.xl,
                                  ),
                                  itemCount: visibleTopics.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: AppSpacing.md),
                                  itemBuilder: (context, index) {
                                    final topic = visibleTopics[index];
                                    return _TopicCard(
                                      topic: topic,
                                      bookmarked: widget.appState
                                          .isBookmarked(topic.id),
                                      status: ProgressHelpers.getTopicStatus(
                                        bestScore: widget.appState
                                            .getBestScore(topic.id),
                                        totalQuestions:
                                            _questionCountFor(topic.id),
                                      ),
                                      onTap: () =>
                                          widget.onTopicTap?.call(topic),
                                      onToggleBookmark: () => widget.appState
                                          .toggleBookmark(topic.id),
                                    );
                                  },
                                ),
                        ),
                      ],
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

class _TopicCard extends StatelessWidget {
  const _TopicCard({
    required this.topic,
    required this.bookmarked,
    required this.status,
    required this.onTap,
    required this.onToggleBookmark,
  });

  final Topic topic;
  final bool bookmarked;
  final TopicStatus status;
  final VoidCallback onTap;
  final VoidCallback onToggleBookmark;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final isDark = theme.brightness == Brightness.dark;

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          topic.category.toUpperCase(),
                          style: textTheme.labelSmall?.copyWith(
                            color: isDark
                                ? AppColors.tealBright
                                : AppColors.teal,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          topic.title,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip:
                        bookmarked ? 'Remove bookmark' : 'Bookmark topic',
                    onPressed: onToggleBookmark,
                    icon: Icon(
                      bookmarked ? Icons.star_rounded : Icons.star_border_rounded,
                      color: bookmarked
                          ? AppColors.gold
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(
                  topic.summary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Row(
                  children: [
                    StatusBadge.forStatus(status),
                    const Spacer(),
                    Icon(
                      Icons.schedule,
                      size: 14,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${topic.readMinutes} min read',
                      style: textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
  }
}

class _SaveWarningBanner extends StatelessWidget {
  const _SaveWarningBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      borderColor: theme.colorScheme.error.withValues(alpha: 0.4),
      backgroundColor: theme.colorScheme.error.withValues(alpha: 0.08),
      borderRadius: AppRadii.md,
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: theme.colorScheme.error, size: 18),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
