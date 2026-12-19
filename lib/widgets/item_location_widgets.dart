import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/item_location.dart';
import '../services/location_service.dart';

/// Standard OpenStreetMap raster tile server.
///
/// Follows OSM tile usage policy with a valid app `userAgentPackageName` and
/// visible `© OpenStreetMap contributors` attribution. For high-traffic
/// production deployments, swap this URL to a dedicated OSM tile provider.
const String osmTileUrlTemplate =
    'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

/// Valid application package identifier sent in the tile request User-Agent.
const String osmUserAgentPackageName = 'com.example.campusfind';

/// Copyright / attribution page required by OpenStreetMap's tile usage policy.
final Uri osmCopyrightUri = Uri.https('www.openstreetmap.org', '/copyright');

Future<void> _openOsmAttribution() async {
  try {
    await launchUrl(osmCopyrightUri, mode: LaunchMode.externalApplication);
  } catch (e) {
    debugPrint('[ItemLocationWidgets] Failed to open OSM attribution: $e');
  }
}

/// Opens the interactive CampusFind OpenStreetMap location picker and returns
/// the confirmed [ItemLocation], or `null` if cancelled.
Future<ItemLocation?> showLocationPickerScreen(
  BuildContext context, {
  ItemLocation? initialLocation,
  String? defaultLabel,
  LocationService? locationService,
  TileProvider? tileProvider,
}) {
  return Navigator.of(context).push<ItemLocation>(
    MaterialPageRoute<ItemLocation>(
      fullscreenDialog: true,
      builder: (_) => LocationPickerScreen(
        initialLocation: initialLocation,
        defaultLabel: defaultLabel,
        locationService: locationService,
        tileProvider: tileProvider,
      ),
    ),
  );
}

/// Interactive OpenStreetMap picker powered by `flutter_map` supporting both
/// **Use My Current Location** (`geolocator`) and **manual tap-to-pin**
/// selection.
class LocationPickerScreen extends StatefulWidget {
  const LocationPickerScreen({
    super.key,
    this.initialLocation,
    this.defaultLabel,
    this.locationService,
    this.tileProvider,
  });

  final ItemLocation? initialLocation;
  final String? defaultLabel;
  final LocationService? locationService;
  final TileProvider? tileProvider;

  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen> {
  late final LocationService _locationService =
      widget.locationService ?? LocationService();

  final MapController _mapController = MapController();
  late final TextEditingController _labelController;

  late LatLng _selectedLatLng;
  LatLng? _currentGpsLatLng;
  double _currentZoom = 15.5;
  bool _isLocating = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialLocation;
    if (initial != null && initial.isValid) {
      _selectedLatLng = LatLng(initial.latitude, initial.longitude);
      _currentZoom = 17.0;
    } else {
      _selectedLatLng = const LatLng(
        ItemLocation.defaultLatitude,
        ItemLocation.defaultLongitude,
      );
      _currentZoom = 15.5;
    }

    _labelController = TextEditingController(
      text: initial?.label ?? widget.defaultLabel ?? '',
    );
  }

  @override
  void dispose() {
    _mapController.dispose();
    _labelController.dispose();
    super.dispose();
  }

  void _updateSelection(
    LatLng target, {
    bool moveCamera = false,
    double? zoom,
  }) {
    final targetZoom = zoom ?? _currentZoom;
    setState(() {
      _selectedLatLng = target;
      _currentZoom = targetZoom;
      _errorMessage = null;
    });
    if (moveCamera) {
      try {
        _mapController.move(target, targetZoom);
      } catch (_) {
        // MapController may not yet be attached on initial frames or in tests.
      }
    }
  }

  void _zoomBy(double delta) {
    final nextZoom = (_currentZoom + delta).clamp(3.0, 19.0);
    setState(() => _currentZoom = nextZoom);
    try {
      _mapController.move(_mapController.camera.center, nextZoom);
    } catch (_) {
      // Safe fallback if controller is not yet attached.
    }
  }

  Future<void> _useCurrentLocation() async {
    if (_isLocating) return;
    setState(() {
      _isLocating = true;
      _errorMessage = null;
    });

    try {
      final loc = await _locationService.getCurrentLocation(
        defaultLabel: _labelController.text.trim().isNotEmpty
            ? _labelController.text.trim()
            : widget.defaultLabel,
      );
      if (!mounted) return;
      final gpsPoint = LatLng(loc.latitude, loc.longitude);
      setState(() {
        _isLocating = false;
        _currentGpsLatLng = gpsPoint;
      });
      _updateSelection(gpsPoint, moveCamera: true, zoom: 17.0);
    } on LocationFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _isLocating = false;
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLocating = false;
        _errorMessage =
            'Unable to access GPS right now. You can still tap the map to select a location manually.';
      });
    }
  }

  void _confirm() {
    if (!ItemLocation.isValidCoordinates(
      _selectedLatLng.latitude,
      _selectedLatLng.longitude,
    )) {
      setState(() {
        _errorMessage = 'Please select valid coordinates on the map.';
      });
      return;
    }

    final rawLabel = _labelController.text.trim();
    final boundedLabel = rawLabel.isEmpty
        ? null
        : (rawLabel.length > ItemLocation.maxLabelLength
              ? rawLabel.substring(0, ItemLocation.maxLabelLength)
              : rawLabel);

    Navigator.of(context).pop(
      ItemLocation(
        latitude: _selectedLatLng.latitude,
        longitude: _selectedLatLng.longitude,
        label: boundedLabel,
        capturedAt: DateTime.now(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Select Location on Map'),
        actions: <Widget>[
          TextButton.icon(
            onPressed: _isLocating ? null : _useCurrentLocation,
            icon: _isLocating
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location_rounded, size: 18),
            label: const Text('Use GPS'),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              child: Stack(
                children: <Widget>[
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: _selectedLatLng,
                      initialZoom: _currentZoom,
                      minZoom: 3,
                      maxZoom: 19,
                      onTap: (_, point) => _updateSelection(point),
                      onPositionChanged: (camera, _) {
                        _currentZoom = camera.zoom;
                      },
                    ),
                    children: <Widget>[
                      TileLayer(
                        urlTemplate: osmTileUrlTemplate,
                        userAgentPackageName: osmUserAgentPackageName,
                        maxNativeZoom: 19,
                        maxZoom: 19,
                        tileProvider: widget.tileProvider,
                      ),
                      MarkerLayer(
                        markers: <Marker>[
                          if (_currentGpsLatLng != null)
                            Marker(
                              key: const ValueKey<String>(
                                'current_location_marker',
                              ),
                              point: _currentGpsLatLng!,
                              width: 24,
                              height: 24,
                              alignment: Alignment.center,
                              child: const _CurrentLocationDot(),
                            ),
                          Marker(
                            key: const ValueKey<String>(
                              'selected_location_marker',
                            ),
                            point: _selectedLatLng,
                            width: 44,
                            height: 44,
                            alignment: Alignment.topCenter,
                            child: const _LocationPinMarker(),
                          ),
                        ],
                      ),
                      SimpleAttributionLayer.singleLink(
                        text: '© OpenStreetMap contributors',
                        onTap: _openOsmAttribution,
                      ),
                    ],
                  ),
                  Positioned(
                    top: 12,
                    left: 12,
                    right: 12,
                    child: IgnorePointer(
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.68),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'Tap anywhere on the map to place or move the pin',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 12,
                    bottom: 36,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        _MapControlButton(
                          tooltip: 'Zoom in',
                          icon: Icons.add_rounded,
                          onPressed: () => _zoomBy(1),
                        ),
                        const SizedBox(height: 6),
                        _MapControlButton(
                          tooltip: 'Zoom out',
                          icon: Icons.remove_rounded,
                          onPressed: () => _zoomBy(-1),
                        ),
                        const SizedBox(height: 6),
                        _MapControlButton(
                          tooltip: 'Center on pin',
                          icon: Icons.center_focus_strong_rounded,
                          onPressed: () => _updateSelection(
                            _selectedLatLng,
                            moveCamera: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerLowest,
                border: Border(
                  top: BorderSide(color: colorScheme.outlineVariant),
                ),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (_errorMessage != null) ...<Widget>[
                        Container(
                          padding: const EdgeInsets.all(10),
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color: colorScheme.errorContainer,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: <Widget>[
                              Icon(
                                Icons.info_outline_rounded,
                                size: 18,
                                color: colorScheme.onErrorContainer,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _errorMessage!,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onErrorContainer,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      TextField(
                        controller: _labelController,
                        maxLength: ItemLocation.maxLabelLength,
                        decoration: InputDecoration(
                          labelText: 'Location Label (Optional)',
                          hintText: 'e.g. Air University Library entrance',
                          prefixIcon: const Icon(Icons.place_outlined),
                          counterText: '',
                          isDense: true,
                          helperText:
                              'Coordinates: ${_selectedLatLng.latitude.toStringAsFixed(5)}, ${_selectedLatLng.longitude.toStringAsFixed(5)}',
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        alignment: WrapAlignment.end,
                        children: <Widget>[
                          OutlinedButton.icon(
                            onPressed: _isLocating ? null : _useCurrentLocation,
                            icon: const Icon(
                              Icons.my_location_rounded,
                              size: 18,
                            ),
                            label: Text(
                              _isLocating
                                  ? 'Getting Location...'
                                  : 'Use My Current Location',
                            ),
                          ),
                          FilledButton.icon(
                            onPressed: _isLocating ? null : _confirm,
                            icon: const Icon(Icons.check_rounded, size: 18),
                            label: const Text('Confirm Location'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Read-only OpenStreetMap preview card shown on `ItemDetailScreen` when a
/// report has saved coordinates. Never displays the viewer's current location.
class ItemLocationPreviewCard extends StatefulWidget {
  const ItemLocationPreviewCard({
    super.key,
    required this.location,
    this.itemTitle,
    this.locationService,
    this.tileProvider,
  });

  final ItemLocation location;
  final String? itemTitle;
  final LocationService? locationService;
  final TileProvider? tileProvider;

  @override
  State<ItemLocationPreviewCard> createState() =>
      _ItemLocationPreviewCardState();
}

class _ItemLocationPreviewCardState extends State<ItemLocationPreviewCard> {
  late final LocationService _locationService =
      widget.locationService ?? LocationService();

  Future<void> _openMaps({required bool directions}) async {
    try {
      await _locationService.openInGoogleMaps(
        widget.location,
        directions: directions,
      );
    } on LocationFailure catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open Google Maps. Please try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final location = widget.location;
    final target = LatLng(location.latitude, location.longitude);

    return Card(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.map_outlined,
                  size: 20,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Pinned Map Location',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        location.displayLabel,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 200,
            width: double.infinity,
            child: FlutterMap(
              options: MapOptions(
                initialCenter: target,
                initialZoom: 17,
                minZoom: 3,
                maxZoom: 19,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.none,
                ),
              ),
              children: <Widget>[
                TileLayer(
                  urlTemplate: osmTileUrlTemplate,
                  userAgentPackageName: osmUserAgentPackageName,
                  maxNativeZoom: 19,
                  maxZoom: 19,
                  tileProvider: widget.tileProvider,
                ),
                MarkerLayer(
                  markers: <Marker>[
                    Marker(
                      key: const ValueKey<String>('item_location_marker'),
                      point: target,
                      width: 44,
                      height: 44,
                      alignment: Alignment.topCenter,
                      child: const _LocationPinMarker(),
                    ),
                  ],
                ),
                SimpleAttributionLayer.singleLink(
                  text: '© OpenStreetMap contributors',
                  onTap: _openOsmAttribution,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            child: Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Text(
                  location.coordinatesText,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    OutlinedButton.icon(
                      onPressed: () => _openMaps(directions: true),
                      icon: const Icon(Icons.directions_rounded, size: 17),
                      label: const Text('Directions'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => _openMaps(directions: false),
                      icon: const Icon(Icons.open_in_new_rounded, size: 17),
                      label: const Text('Open in Google Maps'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LocationPinMarker extends StatelessWidget {
  const _LocationPinMarker();

  @override
  Widget build(BuildContext context) {
    return const Icon(
      Icons.location_on_rounded,
      size: 42,
      color: Color(0xFFDC2626),
      shadows: <Shadow>[
        Shadow(
          color: Color(0x55000000),
          blurRadius: 6,
          offset: Offset(0, 2),
        ),
      ],
    );
  }
}

class _CurrentLocationDot extends StatelessWidget {
  const _CurrentLocationDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF2563EB),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x44000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
    );
  }
}

class _MapControlButton extends StatelessWidget {
  const _MapControlButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: colorScheme.surfaceContainerLowest.withValues(alpha: 0.94),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: IconButton(
        tooltip: tooltip,
        icon: Icon(icon, size: 20, color: colorScheme.onSurface),
        visualDensity: VisualDensity.compact,
        onPressed: onPressed,
      ),
    );
  }
}
