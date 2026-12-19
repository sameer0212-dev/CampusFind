import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/item_location.dart';

/// User-facing error thrown when foreground GPS retrieval or map launch fails.
class LocationFailure implements Exception {
  const LocationFailure(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => message;
}

/// Handles one-shot, user-triggered foreground GPS lookup and external
/// Google Maps launching. Never tracks users continuously or in the background.
class LocationService {
  LocationService({
    Future<bool> Function()? isServiceEnabled,
    Future<LocationPermission> Function()? checkPermission,
    Future<LocationPermission> Function()? requestPermission,
    Future<Position> Function()? getPosition,
    Future<bool> Function(Uri uri, LaunchMode mode)? launchExternalUrl,
  }) : _isServiceEnabledOverride = isServiceEnabled,
       _checkPermissionOverride = checkPermission,
       _requestPermissionOverride = requestPermission,
       _getPositionOverride = getPosition,
       _launchExternalUrlOverride = launchExternalUrl;

  final Future<bool> Function()? _isServiceEnabledOverride;
  final Future<LocationPermission> Function()? _checkPermissionOverride;
  final Future<LocationPermission> Function()? _requestPermissionOverride;
  final Future<Position> Function()? _getPositionOverride;
  final Future<bool> Function(Uri uri, LaunchMode mode)?
  _launchExternalUrlOverride;

  /// Requests foreground location permission on demand and fetches the device's
  /// current GPS coordinates once.
  Future<ItemLocation> getCurrentLocation({String? defaultLabel}) async {
    final bool serviceEnabled;
    try {
      serviceEnabled = await (_isServiceEnabledOverride != null
          ? _isServiceEnabledOverride()
          : Geolocator.isLocationServiceEnabled());
    } catch (e) {
      debugPrint('[LocationService] Service status check failed: ${e.runtimeType}');
      throw const LocationFailure(
        'Location services are unavailable on this device. Please select a location manually on the map.',
        code: 'service-unavailable',
      );
    }

    if (!serviceEnabled) {
      throw const LocationFailure(
        'GPS / location services are turned off. Please enable location services or select a location manually on the map.',
        code: 'service-disabled',
      );
    }

    LocationPermission permission;
    try {
      permission = await (_checkPermissionOverride != null
          ? _checkPermissionOverride()
          : Geolocator.checkPermission());

      if (permission == LocationPermission.denied) {
        permission = await (_requestPermissionOverride != null
            ? _requestPermissionOverride()
            : Geolocator.requestPermission());
      }
    } catch (e) {
      debugPrint('[LocationService] Permission check failed: ${e.runtimeType}');
      throw const LocationFailure(
        'Could not check location permission. You can still select a location manually on the map.',
        code: 'permission-error',
      );
    }

    if (permission == LocationPermission.denied) {
      throw const LocationFailure(
        'Location permission was denied. You can still move the map to select a location manually.',
        code: 'permission-denied',
      );
    }

    if (permission == LocationPermission.deniedForever) {
      throw const LocationFailure(
        'Location permission is permanently denied in browser/device settings. You can select a location manually on the map.',
        code: 'permission-denied-forever',
      );
    }

    try {
      final position = await (_getPositionOverride != null
          ? _getPositionOverride()
          : Geolocator.getCurrentPosition(
              locationSettings: const LocationSettings(
                accuracy: LocationAccuracy.high,
                timeLimit: Duration(seconds: 15),
              ),
            ));

      if (!ItemLocation.isValidCoordinates(
        position.latitude,
        position.longitude,
      )) {
        throw const LocationFailure(
          'Received invalid GPS coordinates. Please select a location manually on the map.',
          code: 'invalid-coordinates',
        );
      }

      final trimmedLabel = defaultLabel?.trim();
      return ItemLocation(
        latitude: position.latitude,
        longitude: position.longitude,
        label: (trimmedLabel != null && trimmedLabel.isNotEmpty)
            ? trimmedLabel
            : null,
        capturedAt: DateTime.now(),
      );
    } on LocationFailure {
      rethrow;
    } on TimeoutException {
      throw const LocationFailure(
        'GPS signal timed out. Please try again or pick a location manually on the map.',
        code: 'timeout',
      );
    } catch (e) {
      debugPrint('[LocationService] Current position failed: ${e.runtimeType}');
      throw const LocationFailure(
        'Unable to determine your current location. Please select a location manually on the map.',
        code: 'position-error',
      );
    }
  }

  /// Builds a Google Maps link pointing at [latitude], [longitude].
  static Uri buildGoogleMapsUri(double latitude, double longitude) {
    final lat = latitude.toStringAsFixed(6);
    final lng = longitude.toStringAsFixed(6);
    return Uri.https(
      'www.google.com',
      '/maps/search/',
      <String, String>{'api': '1', 'query': '$lat,$lng'},
    );
  }

  /// Builds a Google Maps directions link to [latitude], [longitude].
  static Uri buildGoogleMapsDirectionsUri(double latitude, double longitude) {
    final lat = latitude.toStringAsFixed(6);
    final lng = longitude.toStringAsFixed(6);
    return Uri.https(
      'www.google.com',
      '/maps/dir/',
      <String, String>{'api': '1', 'destination': '$lat,$lng'},
    );
  }

  /// Opens [location] in the external Google Maps app or browser tab.
  Future<void> openInGoogleMaps(
    ItemLocation location, {
    bool directions = false,
  }) async {
    if (!location.isValid) {
      throw const LocationFailure(
        'This report does not contain valid map coordinates.',
        code: 'invalid-coordinates',
      );
    }

    final uri = directions
        ? buildGoogleMapsDirectionsUri(location.latitude, location.longitude)
        : buildGoogleMapsUri(location.latitude, location.longitude);

    final launched = await (_launchExternalUrlOverride != null
        ? _launchExternalUrlOverride(uri, LaunchMode.externalApplication)
        : launchUrl(uri, mode: LaunchMode.externalApplication));

    if (!launched) {
      throw const LocationFailure(
        'Could not open Google Maps on this device.',
        code: 'launch-failed',
      );
    }
  }
}
