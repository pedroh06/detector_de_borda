import 'dart:typed_data';

/// Empacota o resultado de uma captura: a imagem original
/// e os metadados de quando/onde foi feita.
class CaptureData {
  final Uint8List originalBytes;
  final DateTime capturedAt;
  final double? latitude;
  final double? longitude;
  final String? locationError;

  const CaptureData({
    required this.originalBytes,
    required this.capturedAt,
    this.latitude,
    this.longitude,
    this.locationError,
  });

  bool get hasLocation => latitude != null && longitude != null;
}
