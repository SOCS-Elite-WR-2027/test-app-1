import 'package:material_ui/material_ui.dart';

import '../theme/design_tokens.dart';

/// Window width classification for responsive layouts.
enum ScreenSizeClass { compact, medium, expanded }

/// Centers [child] within a readable [maxWidth] and adapts horizontal padding.
class ResponsiveContainer extends StatelessWidget {
  const ResponsiveContainer({
    super.key,
    required this.child,
    this.maxWidth = AppBreakpoints.maxContentWidth,
    this.padding,
  });

  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry? padding;

  /// Classifies [width] into compact, medium, or expanded.
  static ScreenSizeClass classify(double width) {
    if (width >= AppBreakpoints.expanded) {
      return ScreenSizeClass.expanded;
    }
    if (width >= AppBreakpoints.compact) {
      return ScreenSizeClass.medium;
    }
    return ScreenSizeClass.compact;
  }

  /// Horizontal page gutter appropriate for the current screen width.
  static double horizontalPaddingFor(double width) {
    switch (classify(width)) {
      case ScreenSizeClass.compact:
        return AppSpacing.lg;
      case ScreenSizeClass.medium:
        return AppSpacing.xl;
      case ScreenSizeClass.expanded:
        return AppSpacing.xxl;
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final resolvedPadding = padding ??
        EdgeInsets.symmetric(horizontal: horizontalPaddingFor(width));

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: resolvedPadding,
          child: child,
        ),
      ),
    );
  }
}
