import 'package:material_ui/material_ui.dart';

import '../models/saved_place.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/design_tokens.dart';
import '../widgets/app_card.dart';
import '../widgets/app_state_view.dart';
import '../widgets/responsive_container.dart';
import '../widgets/status_badge.dart';
import 'place_form_sheet.dart';

/// Screen for listing, editing, and deleting saved places with reminder radii.
class SavedPlacesScreen extends StatelessWidget {
  const SavedPlacesScreen({
    super.key,
    required this.appState,
    this.onSelectPlace,
  });

  final AppState appState;
  final ValueChanged<SavedPlace>? onSelectPlace;

  Future<void> _editPlace(BuildContext context, SavedPlace place) async {
    final updated = await showPlaceFormSheet(
      context,
      existing: place,
      latitude: place.latitude,
      longitude: place.longitude,
    );
    if (updated != null) {
      await appState.updateSavedPlace(updated);
    }
  }

  Future<void> _deletePlace(BuildContext context, SavedPlace place) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete saved place?'),
        content: Text('Remove "${place.name}" from your saved places?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'Delete',
              style: TextStyle(color: Theme.of(dialogContext).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await appState.deleteSavedPlace(place.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
        title: const Text('Saved Places'),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: appState,
          builder: (context, _) {
            final places = appState.savedPlaces;
            if (places.isEmpty) {
              return const AppEmptyState(
                icon: Icons.bookmark_border,
                title: 'No saved places yet',
                message:
                    'Search for a place or move a pin on the map to save a location with a reminder radius.',
              );
            }

            return ResponsiveContainer(
              maxWidth: AppBreakpoints.maxGridWidth,
              padding: EdgeInsets.zero,
              child: ListView.separated(
                padding: EdgeInsets.fromLTRB(
                  gutter,
                  AppSpacing.lg,
                  gutter,
                  AppSpacing.xxl,
                ),
                itemCount: places.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.md),
                itemBuilder: (context, index) {
                  final place = places[index];
                  return AppCard(
                    onTap: onSelectPlace == null
                        ? null
                        : () {
                            onSelectPlace!(place);
                            Navigator.of(context).pop();
                          },
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.place,
                            color: AppColors.brandPrimary,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      place.name,
                                      style: theme.textTheme.titleMedium,
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  StatusBadge(
                                    label: '${place.radiusMeters.round()} m',
                                    color: AppColors.brandPrimary,
                                  ),
                                ],
                              ),
                              if (place.address.isNotEmpty) ...[
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  place.address,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                '${place.latitude.toStringAsFixed(5)}, ${place.longitude.toStringAsFixed(5)}',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Edit place',
                          onPressed: () => _editPlace(context, place),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                        IconButton(
                          tooltip: 'Delete place',
                          onPressed: () => _deletePlace(context, place),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ],
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}
