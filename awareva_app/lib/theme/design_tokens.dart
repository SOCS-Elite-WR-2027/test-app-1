/// Consistent 4px-grid spacing tokens across the UI.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 40;
}

/// Consistent corner radius tokens for cards, buttons, inputs, and pills.
abstract final class AppRadii {
  static const double sm = 8;
  static const double md = 14;
  static const double lg = 18;
  static const double xl = 20;
  static const double pill = 999;
}

/// Responsive width breakpoints following Material 3 window size classes.
abstract final class AppBreakpoints {
  static const double compact = 600;
  static const double expanded = 900;
  static const double maxContentWidth = 720;
  static const double maxGridWidth = 1040;
}
