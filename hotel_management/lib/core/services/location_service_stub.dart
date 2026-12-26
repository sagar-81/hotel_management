import 'package:hotel_management/core/services/location_service.dart';

Future<GeoPosition> getCurrentPosition() async {
  throw UnsupportedError(
    'Live GPS detection is currently supported in the web browser. Please enter Latitude and Longitude manually.',
  );
}
