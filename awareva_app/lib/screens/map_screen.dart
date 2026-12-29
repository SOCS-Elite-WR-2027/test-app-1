import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../models/reminder.dart';
import '../services/location_service.dart';
import '../services/places_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/design_tokens.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_state_view.dart';
import '../widgets/app_text_input.dart';
import '../widgets/status_badge.dart';
import 'place_form_sheet.dart';
import 'saved_places_screen.dart';

/// Builder signature for creating the map view, allowing widget tests to
/// inject a lightweight stub while production uses [GoogleMap].
typedef MapViewBuilder = Widget Function(
  BuildContext context, {
  required CameraPosition initialCameraPosition,
  required Set<Marker> markers,
  required MapType mapType,
  required VoidCallback onMapReady,
  ValueChanged<LatLng>? onMarkerMoved,
});

/// Interactive Google Maps screen centered on the device's live GPS position,
/// with real Google Places autocomplete search, place details, and error states.
class MapScreen extends StatefulWidget {
  const MapScreen({
    super.key,
    required this.appState,
    this.referenceTime,
    this.locationService,
    this.placesService,
    this.hasApiKey,
    this.isOnlineCheck,
    this.mapLoadTimeout = const Duration(seconds: 12),
    this.mapViewBuilder,
  });

  final AppState appState;
  final DateTime? referenceTime;

  /// Device location service; defaults to [GeolocatorLocationService].
  final LocationService? locationService;

  /// Google Places service; defaults to [GooglePlacesService].
  final PlacesService? placesService;

  /// Overrides compile-time `--dart-define=MAPS_API_KEY` check.
  final bool? hasApiKey;

  /// Optional connectivity check invoked before loading the map.
  final Future<bool> Function()? isOnlineCheck;

  /// Timeout before showing a network/loading error if the map fails to load.
  final Duration mapLoadTimeout;

  /// Optional map builder for widget testing.
  final MapViewBuilder? mapViewBuilder;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  static const String _compiledApiKey = String.fromEnvironment('MAPS_API_KEY');

  late final LocationService _locationService;
  late final PlacesService _placesService;
  final TextEditingController _searchController = TextEditingController();

  GoogleMapController? _mapController;
  MapType _mapType = MapType.normal;
  DeviceLocation? _liveLocation;
  LocationFailureReason? _locationFailure;
  bool _isLoading = true;
  bool _isRefreshing = false;
  String? _errorMessage;
  Timer? _loadTimer;
  Timer? _searchDebounce;
  int _mapAttempt = 0;

  // Place search state.
  List<PlaceSuggestion> _suggestions = const <PlaceSuggestion>[];
  PlaceDetails? _selectedPlace;
  bool _isSearching = false;
  bool _hasSearched = false;
  String? _searchError;

  bool get _hasApiKey {
    if (widget.hasApiKey != null) {
      return widget.hasApiKey!;
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return true;
    }
    return _compiledApiKey.isNotEmpty;
  }

  @override
  void initState() {
    super.initState();
    _locationService =
        widget.locationService ?? const GeolocatorLocationService();
    _placesService = widget.placesService ?? GooglePlacesService();
    _loadMapAndLocation();
  }

  @override
  void dispose() {
    _loadTimer?.cancel();
    _searchDebounce?.cancel();
    _searchController.dispose();
    _mapController?.dispose();
    super.dispose();
  }

  Future<void> _loadMapAndLocation() async {
    _loadTimer?.cancel();
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _locationFailure = null;
      _mapAttempt++;
    });

    if (!_hasApiKey) {
      setState(() {
        _isLoading = false;
        _errorMessage =
            'Google Maps API key is not configured. Add MAPS_API_KEY in android/local.properties to enable the interactive map.';
      });
      return;
    }

    if (widget.isOnlineCheck != null) {
      try {
        final online = await widget.isOnlineCheck!();
        if (!mounted) {
          return;
        }
        if (!online) {
          setState(() {
            _isLoading = false;
            _errorMessage =
                'No internet connection. Map tiles require a network connection to load.';
          });
          return;
        }
      } catch (_) {
        if (!mounted) {
          return;
        }
        setState(() {
          _isLoading = false;
          _errorMessage =
              'Unable to verify network connectivity for Google Maps.';
        });
        return;
      }
    }

    try {
      final position = await _locationService.getCurrentLocation();
      if (!mounted) {
        return;
      }
      setState(() {
        _liveLocation = position;
      });
    } on LocationException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isLoading = false;
        _locationFailure = e.reason;
        _errorMessage = e.message;
      });
      return;
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isLoading = false;
        _locationFailure = LocationFailureReason.unavailable;
        _errorMessage =
            'Current location is currently unavailable. Please try again.';
      });
      return;
    }

    _loadTimer = Timer(widget.mapLoadTimeout, () {
      if (!mounted || !_isLoading) {
        return;
      }
      setState(() {
        _isLoading = false;
        _errorMessage =
            'Map timed out while loading. Check your network connection and API key restrictions.';
      });
    });
  }

  Future<void> _refreshLocation() async {
    if (_isRefreshing) {
      return;
    }
    setState(() => _isRefreshing = true);
    try {
      final position = await _locationService.getCurrentLocation();
      if (!mounted) {
        return;
      }
      setState(() {
        _liveLocation = position;
        _locationFailure = null;
        _errorMessage = null;
      });
      await _mapController?.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(
            target: LatLng(position.latitude, position.longitude),
            zoom: 15,
          ),
        ),
      );
    } on LocationException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _locationFailure = e.reason;
        _errorMessage = e.message;
      });
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    if (value.trim().isEmpty) {
      setState(() {
        _suggestions = const <PlaceSuggestion>[];
        _isSearching = false;
        _hasSearched = false;
        _searchError = null;
      });
      return;
    }

    _searchDebounce = Timer(
      const Duration(milliseconds: 300),
      () => _performSearch(value),
    );
  }

  Future<void> _performSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return;
    }
    setState(() {
      _isSearching = true;
      _searchError = null;
    });

    try {
      final results = await _placesService.autocomplete(
        trimmed,
        latitude: _liveLocation?.latitude,
        longitude: _liveLocation?.longitude,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _suggestions = results;
        _hasSearched = true;
        _isSearching = false;
      });
    } on PlacesException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _suggestions = const <PlaceSuggestion>[];
        _hasSearched = true;
        _isSearching = false;
        _searchError = e.message;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _suggestions = const <PlaceSuggestion>[];
        _hasSearched = true;
        _isSearching = false;
        _searchError = 'Unable to search places right now.';
      });
    }
  }

  Future<void> _selectSuggestion(PlaceSuggestion suggestion) async {
    setState(() {
      _isSearching = true;
      _searchError = null;
    });

    try {
      final details = await _placesService.getPlaceDetails(suggestion.placeId);
      if (!mounted) {
        return;
      }
      setState(() {
        _selectedPlace = details;
        _suggestions = const <PlaceSuggestion>[];
        _hasSearched = false;
        _isSearching = false;
        _searchController.text = details.name;
      });

      await _mapController?.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(
            target: LatLng(details.latitude, details.longitude),
            zoom: 16,
          ),
        ),
      );
    } on PlacesException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isSearching = false;
        _searchError = e.message;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isSearching = false;
        _searchError = 'Could not load place details.';
      });
    }
  }

  Future<void> _selectPinAt(LatLng position, {String? initialName}) async {
    setState(() {
      _selectedPlace = PlaceDetails(
        placeId: 'pin_${position.latitude}_${position.longitude}',
        name: initialName ?? 'Dropped Pin',
        formattedAddress: 'Looking up address…',
        latitude: position.latitude,
        longitude: position.longitude,
      );
      _suggestions = const <PlaceSuggestion>[];
      _hasSearched = false;
    });

    try {
      final address = await _placesService.reverseGeocode(
        position.latitude,
        position.longitude,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _selectedPlace = PlaceDetails(
          placeId: 'pin_${position.latitude}_${position.longitude}',
          name: initialName ?? 'Pinned Location',
          formattedAddress: address,
          latitude: position.latitude,
          longitude: position.longitude,
        );
      });
    } on PlacesException {
      if (!mounted) {
        return;
      }
      setState(() {
        _selectedPlace = PlaceDetails(
          placeId: 'pin_${position.latitude}_${position.longitude}',
          name: initialName ?? 'Pinned Location',
          formattedAddress: _formatCoordinates(
            position.latitude,
            position.longitude,
          ),
          latitude: position.latitude,
          longitude: position.longitude,
        );
      });
    }
  }

  Future<void> _saveSelectedPlace(PlaceDetails place) async {
    final saved = await showPlaceFormSheet(
      context,
      initialName: place.name,
      initialAddress: place.formattedAddress,
      latitude: place.latitude,
      longitude: place.longitude,
    );
    if (saved != null) {
      await widget.appState.addSavedPlace(saved);
    }
  }

  void _openSavedPlaces() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => SavedPlacesScreen(
          appState: widget.appState,
          onSelectPlace: (place) {
            setState(() {
              _selectedPlace = PlaceDetails(
                placeId: place.id,
                name: place.name,
                formattedAddress: place.address,
                latitude: place.latitude,
                longitude: place.longitude,
              );
            });
            _mapController?.animateCamera(
              CameraUpdate.newCameraPosition(
                CameraPosition(
                  target: LatLng(place.latitude, place.longitude),
                  zoom: 16,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {
      _suggestions = const <PlaceSuggestion>[];
      _selectedPlace = null;
      _hasSearched = false;
      _isSearching = false;
      _searchError = null;
    });
  }

  void _onMapReady() {
    _loadTimer?.cancel();
    if (!mounted) {
      return;
    }
    setState(() {
      _isLoading = false;
      _errorMessage = null;
    });
  }

  Set<Marker> _buildMarkers(
    DeviceLocation liveLocation,
    List<Reminder> locatedReminders,
  ) {
    final markers = <Marker>{
      Marker(
        markerId: const MarkerId('current-location'),
        position: LatLng(liveLocation.latitude, liveLocation.longitude),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueViolet),
        infoWindow: const InfoWindow(
          title: 'Your live position',
          snippet: 'Current device location',
        ),
      ),
    };

    final selected = _selectedPlace;
    if (selected != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('selected-place'),
          position: LatLng(selected.latitude, selected.longitude),
          draggable: true,
          onDragEnd: (pos) => _selectPinAt(pos, initialName: selected.name),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
          infoWindow: InfoWindow(
            title: selected.name,
            snippet: selected.formattedAddress,
          ),
        ),
      );
    }

    for (final place in widget.appState.savedPlaces) {
      markers.add(
        Marker(
          markerId: MarkerId('saved_${place.id}'),
          position: LatLng(place.latitude, place.longitude),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
          infoWindow: InfoWindow(
            title: place.name,
            snippet: '${place.address} (${place.radiusMeters.round()} m)',
          ),
        ),
      );
    }

    for (final r in locatedReminders) {
      if (r.latitude != null && r.longitude != null) {
        markers.add(
          Marker(
            markerId: MarkerId(r.id),
            position: LatLng(r.latitude!, r.longitude!),
            infoWindow: InfoWindow(
              title: r.title,
              snippet: r.locationName,
            ),
          ),
        );
      }
    }
    return markers;
  }

  void _toggleMapType() {
    setState(() {
      _mapType = _mapType == MapType.normal ? MapType.hybrid : MapType.normal;
    });
  }

  String _formatCoordinates(double lat, double lng) {
    return '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}';
  }

  String get _errorTitle {
    switch (_locationFailure) {
      case LocationFailureReason.gpsDisabled:
        return 'GPS is disabled';
      case LocationFailureReason.permissionDenied:
      case LocationFailureReason.permissionDeniedForever:
        return 'Location permission required';
      case LocationFailureReason.unavailable:
        return 'Location unavailable';
      case null:
        return 'Map unavailable';
    }
  }

  Future<void> _openSettingsForFailure() async {
    if (_locationFailure == LocationFailureReason.gpsDisabled) {
      await _locationService.openLocationSettings();
    } else if (_locationFailure ==
        LocationFailureReason.permissionDeniedForever) {
      await _locationService.openAppSettings();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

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
        title: const Text('Map'),
        actions: [
          IconButton(
            tooltip: 'Refresh location',
            onPressed: _isRefreshing ? null : _refreshLocation,
            icon: _isRefreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.refresh),
          ),
          if (_errorMessage == null && _liveLocation != null) ...[
            IconButton(
              tooltip: 'Saved places',
              onPressed: _openSavedPlaces,
              icon: const Icon(Icons.bookmarks_outlined),
            ),
            IconButton(
              tooltip: 'Toggle map type',
              onPressed: _toggleMapType,
              icon: const Icon(Icons.layers_outlined),
            ),
          ],
        ],
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: widget.appState,
          builder: (context, _) {
            if (_errorMessage != null) {
              final canOpenSettings =
                  _locationFailure == LocationFailureReason.gpsDisabled ||
                      _locationFailure ==
                          LocationFailureReason.permissionDeniedForever;
              return Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AppErrorState(
                    title: _errorTitle,
                    message: _errorMessage!,
                    onRetry: _loadMapAndLocation,
                  ),
                  if (canOpenSettings)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xxl,
                      ),
                      child: AppButton(
                        label: _locationFailure ==
                                LocationFailureReason.gpsDisabled
                            ? 'Open GPS settings'
                            : 'Open app settings',
                        icon: Icons.settings_outlined,
                        variant: AppButtonVariant.outline,
                        onPressed: _openSettingsForFailure,
                      ),
                    ),
                ],
              );
            }

            final liveLocation = _liveLocation;
            if (liveLocation == null) {
              return const AppLoadingState(
                message: 'Getting your live position…',
              );
            }

            final located = widget.appState.reminders
                .where((r) => r.locationName.isNotEmpty)
                .toList(growable: false);
            final markers = _buildMarkers(liveLocation, located);
            final selectedPlace = _selectedPlace;
            final targetLat = selectedPlace?.latitude ?? liveLocation.latitude;
            final targetLng = selectedPlace?.longitude ?? liveLocation.longitude;
            final initialCamera = CameraPosition(
              target: LatLng(targetLat, targetLng),
              zoom: selectedPlace != null ? 16 : 15,
            );

            final circles = <Circle>{
              for (final place in widget.appState.savedPlaces)
                Circle(
                  circleId: CircleId('circle_${place.id}'),
                  center: LatLng(place.latitude, place.longitude),
                  radius: place.radiusMeters,
                  fillColor: AppColors.brandPrimary.withValues(alpha: 0.14),
                  strokeColor: AppColors.brandPrimary,
                  strokeWidth: 2,
                ),
            };

            final mapWidget = widget.mapViewBuilder != null
                ? widget.mapViewBuilder!(
                    context,
                    initialCameraPosition: initialCamera,
                    markers: markers,
                    mapType: _mapType,
                    onMapReady: _onMapReady,
                    onMarkerMoved: (pos) => _selectPinAt(pos),
                  )
                : GoogleMap(
                    key: ValueKey('google-map-$_mapAttempt'),
                    initialCameraPosition: initialCamera,
                    markers: markers,
                    circles: circles,
                    mapType: _mapType,
                    myLocationEnabled: true,
                    myLocationButtonEnabled: false,
                    zoomControlsEnabled: true,
                    onTap: (pos) => _selectPinAt(pos),
                    onMapCreated: (controller) {
                      _mapController = controller;
                      _onMapReady();
                    },
                  );

            final showSuggestionsCard = _isSearching ||
                _searchError != null ||
                _hasSearched ||
                _suggestions.isNotEmpty;

            return Stack(
              children: [
                Positioned.fill(child: mapWidget),
                if (_isLoading)
                  Positioned.fill(
                    child: ColoredBox(
                      color: theme.scaffoldBackgroundColor
                          .withValues(alpha: 0.88),
                      child: const AppLoadingState(
                        message: 'Loading interactive map…',
                      ),
                    ),
                  ),
                Positioned(
                  top: AppSpacing.md,
                  left: AppSpacing.lg,
                  right: AppSpacing.lg,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppTextInput(
                        controller: _searchController,
                        hint: 'Search places, addresses…',
                        prefixIcon: Icons.search,
                        textInputAction: TextInputAction.search,
                        onChanged: _onSearchChanged,
                        onFieldSubmitted: _performSearch,
                        suffixIcon: _searchController.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Clear place search',
                                onPressed: _clearSearch,
                                icon: const Icon(Icons.close),
                              ),
                      ),
                      if (showSuggestionsCard) ...[
                        const SizedBox(height: AppSpacing.xs),
                        _SuggestionsPanel(
                          isSearching: _isSearching,
                          error: _searchError,
                          suggestions: _suggestions,
                          hasSearched: _hasSearched,
                          onSelect: _selectSuggestion,
                        ),
                      ],
                    ],
                  ),
                ),
                Positioned(
                  left: AppSpacing.lg,
                  right: AppSpacing.lg,
                  bottom: AppSpacing.lg,
                  child: selectedPlace != null
                      ? _PlaceDetailsCard(
                          details: selectedPlace,
                          coordinates: _formatCoordinates(
                            selectedPlace.latitude,
                            selectedPlace.longitude,
                          ),
                          onSave: () => _saveSelectedPlace(selectedPlace),
                          onClose: () => setState(() => _selectedPlace = null),
                        )
                      : AppCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.sm,
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.my_location,
                                color: AppColors.brandPrimary,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Live position: ${_formatCoordinates(liveLocation.latitude, liveLocation.longitude)}',
                                      style: theme.textTheme.bodyMedium,
                                    ),
                                    Text(
                                      located.isEmpty
                                          ? 'No reminder locations pinned yet'
                                          : '${located.length} reminder locations saved',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              StatusBadge(
                                label: '${markers.length} pins',
                                color: AppColors.brandPrimary,
                              ),
                            ],
                          ),
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SuggestionsPanel extends StatelessWidget {
  const _SuggestionsPanel({
    required this.isSearching,
    required this.error,
    required this.suggestions,
    required this.hasSearched,
    required this.onSelect,
  });

  final bool isSearching;
  final String? error;
  final List<PlaceSuggestion> suggestions;
  final bool hasSearched;
  final ValueChanged<PlaceSuggestion> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 240),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isSearching)
                const Padding(
                  padding: EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(width: AppSpacing.sm),
                      Text('Searching places…'),
                    ],
                  ),
                )
              else if (error != null)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline,
                        color: theme.colorScheme.error,
                        size: 18,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          error!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else if (hasSearched && suggestions.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Text(
                    'No places found for your search.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              else ...[
                for (final suggestion in suggestions)
                  ListTile(
                    dense: true,
                    leading: const Icon(
                      Icons.place_outlined,
                      color: AppColors.brandPrimary,
                    ),
                    title: Text(suggestion.primaryText),
                    subtitle: suggestion.secondaryText.isNotEmpty
                        ? Text(suggestion.secondaryText)
                        : null,
                    onTap: () => onSelect(suggestion),
                  ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xs,
                  ),
                  child: Text(
                    'Powered by Google',
                    textAlign: TextAlign.right,
                    style: theme.textTheme.labelSmall,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PlaceDetailsCard extends StatelessWidget {
  const _PlaceDetailsCard({
    required this.details,
    required this.coordinates,
    required this.onSave,
    required this.onClose,
  });

  final PlaceDetails details;
  final String coordinates;
  final VoidCallback onSave;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.place, color: AppColors.brandPrimary),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  details.name,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: 'Close place details',
                onPressed: onClose,
                icon: const Icon(Icons.close, size: 20),
              ),
            ],
          ),
          if (details.formattedAddress.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              details.formattedAddress,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xs),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(coordinates, style: theme.textTheme.bodySmall),
              Text(
                details.attributions.isNotEmpty
                    ? '${details.attributions.join(', ')} · Powered by Google'
                    : 'Powered by Google',
                style: theme.textTheme.labelSmall,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: 'Save place',
            icon: Icons.bookmark_add_outlined,
            expanded: true,
            onPressed: onSave,
          ),
        ],
      ),
    );
  }
}
