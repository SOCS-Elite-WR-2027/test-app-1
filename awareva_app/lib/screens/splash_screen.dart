import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/design_tokens.dart';
import '../widgets/app_button.dart';

/// Smooth branded splash screen shown during cold start while app services
/// initialize.
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    this.statusMessage = 'Preparing your offline workspace…',
    this.errorMessage,
    this.onRetry,
  });

  /// Status text shown below the loading indicator while initializing.
  final String statusMessage;

  /// Non-null when initialization fails; switches the splash to an error state.
  final String? errorMessage;

  /// Called when the user taps "Try again" in the error state.
  final VoidCallback? onRetry;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fade = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
    );
    _scale = Tween<double>(begin: 0.9, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOutBack,
      ),
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasError = widget.errorMessage != null;

    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.brandIndigoDeep,
              AppColors.brandPrimary,
              AppColors.brandViolet,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: FadeTransition(
                  opacity: _fade,
                  child: ScaleTransition(
                    scale: _scale,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 108,
                          height: 108,
                          decoration: BoxDecoration(
                            borderRadius: const BorderRadius.all(
                              Radius.circular(28),
                            ),
                            border: Border.all(
                              color: AppColors.brandLavender
                                  .withValues(alpha: 0.45),
                              width: 2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.brandIndigoDeep
                                    .withValues(alpha: 0.45),
                                blurRadius: 24,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Image.asset(
                            'assets/branding/remindmethere_logo.png',
                            fit: BoxFit.cover,
                            semanticLabel: 'RemindMeThere logo',
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        Text(
                          'Awareva',
                          textAlign: TextAlign.center,
                          style: textTheme.displaySmall?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Know your rights. Learn Safety.',
                          textAlign: TextAlign.center,
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppColors.brandLavender,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xxl),
                        if (hasError) ...[
                          Container(
                            padding: const EdgeInsets.all(AppSpacing.lg),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.24),
                              borderRadius: const BorderRadius.all(
                                Radius.circular(AppRadii.lg),
                              ),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.24),
                              ),
                            ),
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.error_outline,
                                  color: Colors.white,
                                  size: 28,
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Text(
                                  widget.errorMessage!,
                                  textAlign: TextAlign.center,
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: Colors.white,
                                  ),
                                ),
                                if (widget.onRetry != null) ...[
                                  const SizedBox(height: AppSpacing.lg),
                                  AppButton(
                                    label: 'Try again',
                                    icon: Icons.refresh,
                                    variant: AppButtonVariant.secondary,
                                    expanded: true,
                                    onPressed: widget.onRetry,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ] else ...[
                          Semantics(
                            liveRegion: true,
                            label: widget.statusMessage,
                            child: Column(
                              children: [
                                const SizedBox(
                                  width: 28,
                                  height: 28,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.8,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.white,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.md),
                                Text(
                                  widget.statusMessage,
                                  textAlign: TextAlign.center,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: Colors.white.withValues(alpha: 0.85),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
