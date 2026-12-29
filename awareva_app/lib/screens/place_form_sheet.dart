import 'package:material_ui/material_ui.dart';

import '../models/saved_place.dart';
import '../theme/app_theme.dart';
import '../theme/design_tokens.dart';
import '../utils/validation_helpers.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_text_input.dart';
import '../widgets/status_badge.dart';

/// Opens a modal sheet to review a place's address, coordinates, and
/// adjustable reminder radius before saving or updating it.
Future<SavedPlace?> showPlaceFormSheet(
  BuildContext context, {
  SavedPlace? existing,
  String initialName = '',
  String initialAddress = '',
  required double latitude,
  required double longitude,
  double initialRadiusMeters = 250,
}) {
  return showModalBottomSheet<SavedPlace>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => PlaceFormSheet(
      existing: existing,
      initialName: initialName,
      initialAddress: initialAddress,
      latitude: latitude,
      longitude: longitude,
      initialRadiusMeters: initialRadiusMeters,
    ),
  );
}

/// Form sheet for saving or editing a [SavedPlace] with adjustable radius.
class PlaceFormSheet extends StatefulWidget {
  const PlaceFormSheet({
    super.key,
    this.existing,
    this.initialName = '',
    this.initialAddress = '',
    required this.latitude,
    required this.longitude,
    this.initialRadiusMeters = 250,
  });

  final SavedPlace? existing;
  final String initialName;
  final String initialAddress;
  final double latitude;
  final double longitude;
  final double initialRadiusMeters;

  @override
  State<PlaceFormSheet> createState() => _PlaceFormSheetState();
}

class _PlaceFormSheetState extends State<PlaceFormSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late double _radiusMeters;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.existing?.name ?? widget.initialName,
    );
    _radiusMeters =
        (widget.existing?.radiusMeters ?? widget.initialRadiusMeters)
            .clamp(50, 2000);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    final now = DateTime.now();
    final existing = widget.existing;
    final address = existing?.address.isNotEmpty == true
        ? existing!.address
        : widget.initialAddress;

    Navigator.of(context).pop(
      SavedPlace(
        id: existing?.id ?? 'place_${now.microsecondsSinceEpoch}',
        name: ValidationHelpers.sanitize(_nameController.text),
        address: address,
        latitude: existing?.latitude ?? widget.latitude,
        longitude: existing?.longitude ?? widget.longitude,
        radiusMeters: _radiusMeters.roundToDouble(),
        createdAt: existing?.createdAt ?? now,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final lat = widget.existing?.latitude ?? widget.latitude;
    final lng = widget.existing?.longitude ?? widget.longitude;
    final address = widget.existing?.address ?? widget.initialAddress;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.xl,
          0,
          AppSpacing.xl,
          AppSpacing.xl + bottomInset,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _isEditing ? 'Edit Saved Place' : 'Save Place',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextInput(
                controller: _nameController,
                label: 'Place name',
                hint: 'Home, Office, City Pharmacy',
                prefixIcon: Icons.place_outlined,
                validator: (v) =>
                    ValidationHelpers.validateRequired(v, field: 'Place name') ??
                    ValidationHelpers.validateSafeText(v, field: 'Place name'),
              ),
              const SizedBox(height: AppSpacing.md),
              AppCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (address.isNotEmpty) ...[
                      Text('Address', style: theme.textTheme.labelSmall),
                      const SizedBox(height: AppSpacing.xs),
                      Text(address, style: theme.textTheme.bodyMedium),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                    Text('Coordinates', style: theme.textTheme.labelSmall),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Reminder radius', style: theme.textTheme.titleSmall),
                  StatusBadge(
                    label: '${_radiusMeters.round()} m',
                    color: AppColors.brandPrimary,
                  ),
                ],
              ),
              Slider(
                value: _radiusMeters,
                min: 50,
                max: 2000,
                divisions: 39,
                label: '${_radiusMeters.round()} m',
                onChanged: (value) => setState(() => _radiusMeters = value),
              ),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: _isEditing ? 'Update place' : 'Save place',
                icon: Icons.bookmark_add_outlined,
                expanded: true,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
