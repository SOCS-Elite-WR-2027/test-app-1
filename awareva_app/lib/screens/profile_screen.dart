import 'package:material_ui/material_ui.dart';

import '../services/auth_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/design_tokens.dart';
import '../utils/validation_helpers.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_text_input.dart';
import '../widgets/responsive_container.dart';

/// Profile & settings screen with account details, safe profile editing,
/// theme/notification/location preferences, and logout.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.appState,
    this.user,
    this.authService,
    this.onUserUpdated,
    this.onExploreTopics,
    this.onLogout,
  });

  final AppState appState;
  final AuthUser? user;
  final AuthService? authService;
  final ValueChanged<AuthUser>? onUserUpdated;
  final VoidCallback? onExploreTopics;
  final VoidCallback? onLogout;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Future<void> _editProfile() async {
    final currentName = widget.user?.displayName ?? '';
    final updatedName = await showDialog<String>(
      context: context,
      builder: (_) => _EditProfileDialog(initialName: currentName),
    );
    if (updatedName == null || !mounted) {
      return;
    }

    final auth = widget.authService;
    if (auth == null) {
      return;
    }
    try {
      final updatedUser = await auth.updateDisplayName(updatedName);
      if (!mounted) {
        return;
      }
      widget.onUserUpdated?.call(updatedUser);
    } on AuthException catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = widget.user?.displayName?.trim().isNotEmpty == true
        ? widget.user!.displayName!
        : 'RemindMeThere Member';
    final email = widget.user?.email ?? 'Signed in';
    final gutter = ResponsiveContainer.horizontalPaddingFor(
      MediaQuery.sizeOf(context).width,
    );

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
        title: const Text('Profile'),
      ),
      body: SafeArea(
        child: ResponsiveContainer(
          maxWidth: AppBreakpoints.maxContentWidth,
          padding: EdgeInsets.zero,
          child: ListenableBuilder(
            listenable: widget.appState,
            builder: (context, _) {
              final settings = widget.appState.settings;
              return ListView(
                padding: EdgeInsets.fromLTRB(
                  gutter,
                  AppSpacing.lg,
                  gutter,
                  AppSpacing.xxl,
                ),
                children: [
                  AppCard(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 28,
                          backgroundColor:
                              AppColors.brandPrimary.withValues(alpha: 0.14),
                          child: const Icon(
                            Icons.person_outline,
                            color: AppColors.brandPrimary,
                            size: 30,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.lg),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(name, style: theme.textTheme.titleLarge),
                              const SizedBox(height: AppSpacing.xs),
                              Text(email, style: theme.textTheme.bodySmall),
                            ],
                          ),
                        ),
                        if (widget.authService != null && widget.user != null)
                          IconButton(
                            tooltip: 'Edit profile',
                            onPressed: _editProfile,
                            icon: const Icon(Icons.edit_outlined),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Theme', style: theme.textTheme.titleMedium),
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          spacing: AppSpacing.sm,
                          children: [
                            ChoiceChip(
                              label: const Text('System'),
                              selected: settings.themeMode == ThemeMode.system,
                              onSelected: (_) => widget.appState
                                  .setThemeMode(ThemeMode.system),
                            ),
                            ChoiceChip(
                              label: const Text('Light'),
                              selected: settings.themeMode == ThemeMode.light,
                              onSelected: (_) => widget.appState
                                  .setThemeMode(ThemeMode.light),
                            ),
                            ChoiceChip(
                              label: const Text('Dark'),
                              selected: settings.themeMode == ThemeMode.dark,
                              onSelected: (_) =>
                                  widget.appState.setThemeMode(ThemeMode.dark),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        SwitchListTile(
                          title: const Text('Notifications'),
                          subtitle: const Text(
                            'Receive time and location reminder alerts',
                          ),
                          value: settings.notificationsEnabled,
                          onChanged: widget.appState.setNotificationsEnabled,
                        ),
                        const Divider(height: 1),
                        SwitchListTile(
                          title: const Text('Location services'),
                          subtitle: const Text(
                            'Enable live GPS and geofence monitoring',
                          ),
                          value: settings.locationEnabled,
                          onChanged: widget.appState.setLocationEnabled,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Saved activity',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          '${widget.appState.reminders.length} reminders · ${widget.appState.bookmarks.length} bookmarked topics',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.onExploreTopics != null) ...[
                    const SizedBox(height: AppSpacing.lg),
                    AppButton(
                      label: 'Explore Topics',
                      icon: Icons.menu_book_outlined,
                      variant: AppButtonVariant.outline,
                      expanded: true,
                      onPressed: widget.onExploreTopics,
                    ),
                  ],
                  if (widget.onLogout != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    AppButton(
                      label: 'Sign out',
                      icon: Icons.logout,
                      variant: AppButtonVariant.danger,
                      expanded: true,
                      onPressed: widget.onLogout,
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _EditProfileDialog extends StatefulWidget {
  const _EditProfileDialog({required this.initialName});

  final String initialName;

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit profile'),
      content: Form(
        key: _formKey,
        child: AppTextInput(
          controller: _nameController,
          label: 'Full name',
          hint: 'Alex Rivera',
          prefixIcon: Icons.person_outline,
          autofocus: true,
          validator: (v) =>
              ValidationHelpers.validateMinLength(v, 2, field: 'Full name') ??
              ValidationHelpers.validateSafeText(v, field: 'Full name'),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) {
              return;
            }
            Navigator.of(context).pop(
              ValidationHelpers.sanitize(_nameController.text),
            );
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
