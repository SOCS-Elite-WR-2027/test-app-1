import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../models/reminder.dart';
import '../services/location_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/design_tokens.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_state_view.dart';
import '../widgets/status_badge.dart';

/// Builder signature for creating the map view, allowing widget tests to
/// inject a lightweight stub while production uses [GoogleMap].
typedef MapViewBuilder = Widget Function(
  BuildContext context, {
  required CameraPosition initialCameraPosition,
  required Set<Marker> markers,
  required MapType mapType,
  required VoidCallback onMapReady,
});

/// Interactive Google Maps screen centered on the device's live GPS position,
/// handling permission denials, disabled GPS, unavailable location, and
/// network/map-load errors without hardcoded coordinates.
class MapScreen extends StatefulWidget {
  const MapScreen({
    super.key,
    required this.appState,
    this.referenceTime,
    this.locationService,
    this.hasApiKey,
    this.isOnlineCheck,
    this.mapLoadTimeout = const Duration(seconds: 12),
    this.mapViewBuilder,
  });

  final AppState appState;
  final DateTime? referenceTime;

  /// Device location service; defaults to [GeolocatorLocationService].
  final LocationService? locationService;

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

  GoogleMapController? _mapController;
  MapType _mapType = MapType.normal;
  DeviceLocation? _liveLocation;
  LocationFailureReason? _locationFailure;
  bool _isLoading = true;
  bool _isRefreshing = false;
  String? _errorMessage;
  Timer? _loadTimer;
  int _mapAttempt = 0;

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
    _loadMapAndLocation();
  }

  @override
  void dispose() {
    _loadTimer?.cancel();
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

  String _formatCoordinates(DeviceLocation loc) {
    return '${loc.latitude.toStringAsFixed(4)}, ${loc.longitude.toStringAsFixed(4)}';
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
          if (_errorMessage == null && _liveLocation != null)
            IconButton(
              tooltip: 'Toggle map type',
              onPressed: _toggleMapType,
              icon: const Icon(Icons.layers_outlined),
            ),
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
            final initialCamera = CameraPosition(
              target: LatLng(liveLocation.latitude, liveLocation.longitude),
              zoom: 15,
            );

            final mapWidget = widget.mapViewBuilder != null
                ? widget.mapViewBuilder!(
                    context,
                    initialCameraPosition: initialCamera,
                    markers: markers,
                    mapType: _mapType,
                    onMapReady: _onMapReady,
                  )
                : GoogleMap(
                    key: ValueKey('google-map-$_mapAttempt'),
                    initialCameraPosition: initialCamera,
                    markers: markers,
                    mapType: _mapType,
                    myLocationEnabled: true,
                    myLocationButtonEnabled: false,
                    zoomControlsEnabled: true,
                    onMapCreated: (controller) {
                      _mapController = controller;
                      _onMapReady();
                    },
                  );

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
                  left: AppSpacing.lg,
                  right: AppSpacing.lg,
                  bottom: AppSpacing.lg,
                  child: AppCard(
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
                                'Live position: ${_formatCoordinates(liveLocation)}',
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
