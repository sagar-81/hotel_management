import 'location_service_stub.dart'
    if (dart.library.js_interop) 'location_service_web.dart' as impl;

class GeoPosition {
  const GeoPosition({required this.latitude, required this.longitude, this.accuracyMeters});

  final double latitude;
  final double longitude;
  final double? accuracyMeters;
}

abstract final class LocationService {
  static Future<GeoPosition> getCurrentPosition() => impl.getCurrentPosition();
}
