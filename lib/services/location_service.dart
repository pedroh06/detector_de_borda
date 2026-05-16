import 'package:geolocator/geolocator.dart';

/// Resultado da tentativa de obter a localização.
class LocationResult {
  final double? latitude;
  final double? longitude;
  final String? error;

  const LocationResult({this.latitude, this.longitude, this.error});

  bool get success => latitude != null && longitude != null;
}

/// Encapsula a lógica de pegar coordenadas do dispositivo,
/// inclusive solicitação de permissão.
class LocationService {
  /// Pede permissão (se necessário) e retorna a posição atual.
  /// Nunca lança exceção — sempre retorna [LocationResult] com `error`
  /// preenchido quando algo dá errado.
  static Future<LocationResult> getCurrentLocation() async {
    try {
      final servicesEnabled = await Geolocator.isLocationServiceEnabled();
      if (!servicesEnabled) {
        return const LocationResult(
          error: 'Serviço de localização desativado.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return const LocationResult(
            error: 'Permissão de localização negada.',
          );
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return const LocationResult(
          error: 'Permissão de localização negada permanentemente.',
        );
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );

      return LocationResult(latitude: pos.latitude, longitude: pos.longitude);
    } catch (e) {
      return LocationResult(error: 'Falha ao obter localização: $e');
    }
  }
}
