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

    // കൃത്യമായ ലൊക്കേഷൻ ലഭിക്കാൻ High Accuracy നൽകുന്നു
    final position = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );

    try {
      final places = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      final place = places.first;

      final List<String> addressParts = [];

      // 1. സ്ട്രീറ്റ് അല്ലെങ്കിൽ കൃത്യമായ ലാൻഡ്മാർക്ക് പേര്
      if (place.street != null &&
          place.street!.isNotEmpty &&
          place.street != place.locality) {
        addressParts.add(place.street!);
      }

      // 2. ചെറിയ ഏരിയ / സബ്-ലൊക്കാലിറ്റി
      if (place.subLocality != null &&
          place.subLocality!.isNotEmpty &&
          !addressParts.contains(place.subLocality)) {
        addressParts.add(place.subLocality!);
      }

      // 3. പ്രധാന സിറ്റി / ടൗൺ (Locality)
      if (place.locality != null &&
          place.locality!.isNotEmpty &&
          !addressParts.contains(place.locality)) {
        addressParts.add(place.locality!);
      }

      // മേൽപ്പറഞ്ഞ വിവരങ്ങൾ ലഭിച്ചില്ലെങ്കിൽ അഡ്മിനിസ്ട്രേറ്റീവ് ഏരിയ ഉപയോഗിക്കുന്നു
      if (addressParts.isEmpty && place.administrativeArea != null) {
        addressParts.add(place.administrativeArea!);
      }

      final label = addressParts.isNotEmpty
          ? addressParts.join(', ')
          : 'Current location';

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