import 'package:cloud_firestore/cloud_firestore.dart';

/// Optional map coordinates and readable label attached to a Lost or Found report.
///
/// Stored on `items/{itemId}.location` only when explicitly selected by the user.
class ItemLocation {
  const ItemLocation({
    required this.latitude,
    required this.longitude,
    this.label,
    this.capturedAt,
  });

  /// Default map center: Air University, Sector E-9, Islamabad.
  static const double defaultLatitude = 33.7138;
  static const double defaultLongitude = 73.0247;
  static const String defaultCampusLabel = 'Air University Islamabad';

  static const int maxLabelLength = 120;

  final double latitude;
  final double longitude;
  final String? label;
  final DateTime? capturedAt;

  /// Returns true when [lat] and [lng] are finite geographic coordinates.
  static bool isValidCoordinates(double lat, double lng) {
    return lat.isFinite &&
        lng.isFinite &&
        lat >= -90.0 &&
        lat <= 90.0 &&
        lng >= -180.0 &&
        lng <= 180.0;
  }

  bool get isValid => isValidCoordinates(latitude, longitude);

  /// Formatted coordinate string rounded to 5 decimal places (~1 m precision).
  String get coordinatesText =>
      '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';

  /// Best human-readable label for display, falling back to formatted coordinates.
  String get displayLabel {
    final trimmed = label?.trim();
    if (trimmed != null && trimmed.isNotEmpty) {
      return trimmed;
    }
    return coordinatesText;
  }

  /// Parses an [ItemLocation] from a Firestore field value, returning `null`
  /// when absent or malformed so legacy items continue loading safely.
  static ItemLocation? fromMap(Object? raw) {
    if (raw is! Map) return null;

    final rawLat = raw['latitude'];
    final rawLng = raw['longitude'];
    final double? lat = rawLat is num ? rawLat.toDouble() : null;
    final double? lng = rawLng is num ? rawLng.toDouble() : null;
    if (lat == null || lng == null || !isValidCoordinates(lat, lng)) {
      return null;
    }

    final rawLabel = raw['label'];
    String? cleanLabel;
    if (rawLabel is String) {
      final trimmed = rawLabel.trim();
      if (trimmed.isNotEmpty) {
        cleanLabel = trimmed.length > maxLabelLength
            ? trimmed.substring(0, maxLabelLength)
            : trimmed;
      }
    }

    final rawCaptured = raw['capturedAt'];
    DateTime? capturedAt;
    if (rawCaptured is Timestamp) {
      capturedAt = rawCaptured.toDate();
    } else if (rawCaptured is DateTime) {
      capturedAt = rawCaptured;
    }

    return ItemLocation(
      latitude: lat,
      longitude: lng,
      label: cleanLabel,
      capturedAt: capturedAt,
    );
  }

  /// Serializes this location for Firestore storage using numeric coordinates
  /// and a Firestore [Timestamp] for `capturedAt`.
  Map<String, dynamic> toFirestore() {
    final trimmedLabel = label?.trim();
    final boundedLabel = (trimmedLabel != null && trimmedLabel.isNotEmpty)
        ? (trimmedLabel.length > maxLabelLength
              ? trimmedLabel.substring(0, maxLabelLength)
              : trimmedLabel)
        : null;

    return <String, dynamic>{
      'latitude': latitude,
      'longitude': longitude,
      'label': boundedLabel,
      'capturedAt': capturedAt != null
          ? Timestamp.fromDate(capturedAt!)
          : FieldValue.serverTimestamp(),
    };
  }

  ItemLocation copyWith({
    double? latitude,
    double? longitude,
    String? label,
    bool clearLabel = false,
    DateTime? capturedAt,
  }) {
    return ItemLocation(
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      label: clearLabel ? null : (label ?? this.label),
      capturedAt: capturedAt ?? this.capturedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ItemLocation &&
        other.latitude == latitude &&
        other.longitude == longitude &&
        other.label == label;
  }

  @override
  int get hashCode => Object.hash(latitude, longitude, label);
}
