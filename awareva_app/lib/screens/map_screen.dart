import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../models/reminder.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/design_tokens.dart';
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

/// Interactive Google Maps screen displaying pinned reminder locations with
/// loading, network/timeout, and missing-API-key error handling.
class MapScreen extends StatefulWidget {
  const MapScreen({
    super.key,
    required this.appState,
    this.referenceTime,
    this.hasApiKey,
    this.isOnlineCheck,
    this.mapLoadTimeout = const Duration(seconds: 12),
    this.mapViewBuilder,
  });

  final AppState appState;
  final DateTime? referenceTime;

  /// Overrides compile-time `--dart-define=MAPS_API_KEY` check.
  final bool? hasApiKey;

  /// Optional connectivity check invoked before loading the map.
  final Future<bool> Function()? isOnlineCheck;

  /// Timeout before showing a network/loading error if the map fails to load.
  final Duration mapLoadTimeout;

  /// Optional map builder for widget testing.
  final MapViewBuilder? mapViewBuilder;

  static const CameraPosition defaultCamera = CameraPosition(
    target: LatLng(37.7749, -122.4194),
    zoom: 12,
  );

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  static const String _compiledApiKey = String.fromEnvironment('MAPS_API_KEY');

  GoogleMapController? _mapController;
  MapType _mapType = MapType.normal;
  bool _isLoading = true;
  String? _errorMessage;
  Timer? _loadTimer;
  int _mapAttempt = 0;

  bool get _hasApiKey {
    if (widget.hasApiKey != null) {
      return widget.hasApiKey!;
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      // On Android, the key is supplied via AndroidManifest ${MAPS_API_KEY};
      // allow map initialization unless explicitly empty via dart-define.
      return true;
    }
    return _compiledApiKey.isNotEmpty;
  }

  @override
  void initState() {
    super.initState();
    _startMapLoad();
  }

  @override
  void dispose() {
    _loadTimer?.cancel();
    _mapController?.dispose();
    super.dispose();
  }

  Future<void> _startMapLoad() async {
    _loadTimer?.cancel();
    setState(() {
      _isLoading = true;
      _errorMessage = null;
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

  Set<Marker> _buildMarkers(List<Reminder> located) {
    final markers = <Marker>{};
    for (var i = 0; i < located.length; i++) {
      final r = located[i];
      final lat = r.latitude ??
          (MapScreen.defaultCamera.target.latitude + (i * 0.008));
      final lng = r.longitude ??
          (MapScreen.defaultCamera.target.longitude + (i * 0.008));
      markers.add(
        Marker(
          markerId: MarkerId(r.id),
          position: LatLng(lat, lng),
          infoWindow: InfoWindow(
            title: r.title,
            snippet: r.locationName,
          ),
        ),
      );
    }
    return markers;
  }

  void _toggleMapType() {
    setState(() {
      _mapType = _mapType == MapType.normal ? MapType.hybrid : MapType.normal;
    });
  }

  Future<void> _recenter() async {
    await _mapController?.animateCamera(
      CameraUpdate.newCameraPosition(MapScreen.defaultCamera),
    );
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
          if (_errorMessage == null) ...[
            IconButton(
              tooltip: 'Toggle map type',
              onPressed: _toggleMapType,
              icon: const Icon(Icons.layers_outlined),
            ),
            IconButton(
              tooltip: 'Recenter map',
              onPressed: _recenter,
              icon: const Icon(Icons.my_location),
            ),
          ],
        ],
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: widget.appState,
          builder: (context, _) {
            final located = widget.appState.reminders
                .where((r) => r.locationName.isNotEmpty)
                .toList(growable: false);
            final markers = _buildMarkers(located);

            if (_errorMessage != null) {
              return AppErrorState(
                title: 'Map unavailable',
                message: _errorMessage!,
                onRetry: _startMapLoad,
              );
            }

            final mapWidget = widget.mapViewBuilder != null
                ? widget.mapViewBuilder!(
                    context,
                    initialCameraPosition: MapScreen.defaultCamera,
                    markers: markers,
                    mapType: _mapType,
                    onMapReady: _onMapReady,
                  )
                : GoogleMap(
                    key: ValueKey('google-map-$_mapAttempt'),
                    initialCameraPosition: MapScreen.defaultCamera,
                    markers: markers,
                    mapType: _mapType,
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
                          Icons.pin_drop_outlined,
                          color: AppColors.brandPrimary,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            located.isEmpty
                                ? 'No reminder locations pinned yet'
                                : '${located.length} pinned reminder locations',
                            style: theme.textTheme.bodyMedium,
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
