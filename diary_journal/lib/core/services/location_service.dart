import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

class CapturedLocation {
  const CapturedLocation({
    required this.latitude,
    required this.longitude,
    required this.label,
  });

  final double latitude;
  final double longitude;
  final String label;
}

class LocationService {
  static Future<CapturedLocation?> capture() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return null;
    }

    var permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return null;
    }

    final position = await Geolocator.getCurrentPosition();

    try {
      final places = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      final place = places.first;

      final label = [
        place.locality,
        place.administrativeArea,
        place.country,
      ].whereType<String>().where((item) => item.isNotEmpty).join(', ');

      return CapturedLocation(
        latitude: position.latitude,
        longitude: position.longitude,
        label: label,
      );
    } catch (_) {
      return CapturedLocation(
        latitude: position.latitude,
        longitude: position.longitude,
        label: 'Current location',
      );
    }
  }
}