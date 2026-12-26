import 'dart:async';
import 'dart:js_interop';

import 'package:hotel_management/core/services/location_service.dart';
import 'package:web/web.dart' as web;

Future<GeoPosition> getCurrentPosition() {
  if (!web.window.isSecureContext) {
    return Future.error(
      Exception(
        'Live GPS requires HTTPS or localhost. On a local HTTP IP (like 192.168.x.x), browsers block GPS.',
      ),
    );
  }
  final completer = Completer<GeoPosition>();
  final geo = web.window.navigator.geolocation;

  void onSuccess(web.GeolocationPosition pos) {
    if (!completer.isCompleted) {
      completer.complete(
        GeoPosition(
          latitude: pos.coords.latitude.toDouble(),
          longitude: pos.coords.longitude.toDouble(),
          accuracyMeters: pos.coords.accuracy.toDouble(),
        ),
      );
    }
  }

  void onError(web.GeolocationPositionError err) {
    if (!completer.isCompleted) {
      final msg = switch (err.code) {
        1 => 'Location permission denied. Please allow location access in your browser.',
        2 => 'Unable to detect your GPS location. Please check GPS/Wi-Fi.',
        3 => 'Location detection timed out. Please try again.',
        _ => err.message.isNotEmpty
            ? err.message
            : 'Unable to detect live location.',
      };
      completer.completeError(Exception(msg));
    }
  }

  geo.getCurrentPosition(
    onSuccess.toJS,
    onError.toJS,
    web.PositionOptions(
      enableHighAccuracy: true,
      timeout: 12000,
      maximumAge: 0,
    ),
  );

  return completer.future;
}
