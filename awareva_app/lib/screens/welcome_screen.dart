import 'package:material_ui/material_ui.dart';

import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';

/// First screen users see: brand, promise and a single call to action.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({
    super.key,
    this.onExplore,
    this.onSignIn,
    this.onSignOut,
    this.currentUser,
  });

  /// Called when the user taps "Explore Topics".
  final VoidCallback? onExplore;

  /// Optional callback to open the login/registration flow.
  final VoidCallback? onSignIn;

  /// Optional callback to sign out the active user.
  final VoidCallback? onSignOut;

  /// Currently authenticated user, if any.
  final AuthUser? currentUser;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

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
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 112,
                      height: 112,
                      decoration: BoxDecoration(
                        borderRadius: const BorderRadius.all(
                          Radius.circular(28),
                        ),
                        border: Border.all(
                          color: AppColors.brandLavender.withValues(alpha: 0.45),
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
                    const SizedBox(height: 28),
                    Text(
                      'Awareva',
                      textAlign: TextAlign.center,
                      style: textTheme.displaySmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Know your rights. Learn Safety.',
                      textAlign: TextAlign.center,
                      style: textTheme.titleMedium?.copyWith(
                        color: AppColors.goldSoft,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Simple, practical legal awareness for everyday life.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium?.copyWith(
                        color: Colors.white.withValues(alpha: 0.75),
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 40),
                    AppButton(
                      label: 'Explore Topics',
                      icon: Icons.menu_book_outlined,
                      expanded: true,
                      onPressed: onExplore ?? () {},
                    ),
                    if (currentUser != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: const BorderRadius.all(
                            Radius.circular(14),
                          ),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.24),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.verified_user_outlined,
                              color: Colors.white,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                currentUser!.displayName?.isNotEmpty == true
                                    ? 'Signed in as ${currentUser!.displayName}'
                                    : 'Signed in as ${currentUser!.email}',
                                style: textTheme.bodySmall?.copyWith(
                                  color: Colors.white,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (onSignOut != null)
                              TextButton(
                                onPressed: onSignOut,
                                style: TextButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                ),
                                child: const Text('Sign out'),
                              ),
                          ],
                        ),
                      ),
                    ] else if (onSignIn != null) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: onSignIn,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.45),
                            ),
                            minimumSize: const Size(44, 44),
                            shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.all(
                                Radius.circular(14),
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.person_outline, size: 20),
                          label: const Text('Sign in / Register'),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Text(
                      'Learn offline. Your progress stays on your device.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodySmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
