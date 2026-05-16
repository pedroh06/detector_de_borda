import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// =============================================================
///  Image Processor
///  -------------------------------------------------------------
///  Toda a lógica de processamento de imagem do app.
///
///  Implementações são MANUAIS de propósito (pedagógico):
///   - Tons de cinza pela fórmula de luminância (ITU-R BT.601)
///   - Detecção de bordas pelo operador de Sobel
///   - Threshold (binarização) por comparação direta
///
///  Tudo roda em isolate via [compute] para não travar a UI.
/// =============================================================
class ImageProcessor {
  /// Converte a imagem para tons de cinza.
  /// Roda em isolate.
  static Future<Uint8List> toGrayscale(Uint8List originalBytes) {
    return compute(_grayscaleInIsolate, originalBytes);
  }

  /// Aplica detecção de bordas (Sobel) sobre uma imagem.
  /// Roda em isolate.
  ///
  /// [threshold] é o corte de magnitude para considerar borda
  /// (padrão 100 dá um resultado limpo na maioria das fotos).
  static Future<Uint8List> detectEdges(
    Uint8List originalBytes, {
    int threshold = 100,
  }) {
    return compute(
      _sobelInIsolate,
      _SobelArgs(originalBytes, threshold),
    );
  }

  /// Calcula o mapa de magnitudes do Sobel UMA VEZ
  /// (retorna largura, altura e o array de magnitudes em [0..255]).
  /// Usado pela tela de threshold para evitar reprocessar
  /// a imagem inteira a cada movimento do slider.
  static Future<SobelMagnitudes> computeSobelMagnitudes(Uint8List bytes) {
    return compute(_sobelMagnitudesInIsolate, bytes);
  }

  /// A partir do mapa de magnitudes, aplica um threshold e gera o PNG.
  /// Operação barata, pode ser chamada em tempo real conforme o slider muda.
  static Future<Uint8List> applyThresholdToMagnitudes(
    SobelMagnitudesThresholdArgs args,
  ) {
    return compute(_applyThresholdInIsolate, args);
  }

  /// Binarização simples: pixel > threshold vira branco, senão preto.
  /// Aplicado sobre a imagem em tons de cinza.
  static Future<Uint8List> binarize(Uint8List grayBytes, int threshold) {
    return compute(
      _binarizeInIsolate,
      _BinarizeArgs(grayBytes, threshold),
    );
  }
}

// ============================================================
//  Implementações (top-level, exigidas pelo isolate de compute)
// ============================================================

/// Luminância padrão ITU-R BT.601:
///   Y = 0.299*R + 0.587*G + 0.114*B
Uint8List _grayscaleInIsolate(Uint8List bytes) {
  final src = img.decodeImage(bytes);
  if (src == null) {
    throw Exception('Não foi possível decodificar a imagem.');
  }

  final out = img.Image(width: src.width, height: src.height);

  for (int y = 0; y < src.height; y++) {
    for (int x = 0; x < src.width; x++) {
      final p = src.getPixel(x, y);
      final r = p.r.toDouble();
      final g = p.g.toDouble();
      final b = p.b.toDouble();
      final luminance = (0.299 * r + 0.587 * g + 0.114 * b).round().clamp(0, 255);
      out.setPixelRgb(x, y, luminance, luminance, luminance);
    }
  }

  return Uint8List.fromList(img.encodePng(out));
}

/// Sobel: dois kernels 3x3 (Gx e Gy), magnitude = sqrt(Gx² + Gy²).
/// Pixels acima do threshold viram brancos (borda), o resto fica preto.
Uint8List _sobelInIsolate(_SobelArgs args) {
  final src = img.decodeImage(args.bytes);
  if (src == null) {
    throw Exception('Não foi possível decodificar a imagem.');
  }

  // Garantir tons de cinza primeiro (a fórmula opera sobre intensidade).
  final gray = _grayscale(src);
  final w = gray.width;
  final h = gray.height;

  final out = img.Image(width: w, height: h);

  // Kernels de Sobel
  const gx = [
    [-1, 0, 1],
    [-2, 0, 2],
    [-1, 0, 1],
  ];
  const gy = [
    [-1, -2, -1],
    [0, 0, 0],
    [1, 2, 1],
  ];

  for (int y = 1; y < h - 1; y++) {
    for (int x = 1; x < w - 1; x++) {
      int sumX = 0;
      int sumY = 0;

      for (int j = -1; j <= 1; j++) {
        for (int i = -1; i <= 1; i++) {
          final intensity = gray.getPixel(x + i, y + j).r.toInt();
          sumX += intensity * gx[j + 1][i + 1];
          sumY += intensity * gy[j + 1][i + 1];
        }
      }

      final magnitude = math.sqrt(sumX * sumX + sumY * sumY).round();
      final edge = magnitude > args.threshold ? 255 : 0;
      out.setPixelRgb(x, y, edge, edge, edge);
    }
  }

  return Uint8List.fromList(img.encodePng(out));
}

/// Calcula o mapa completo de magnitudes Sobel (sem aplicar threshold).
/// Usado pra tela de threshold em tempo real.
SobelMagnitudes _sobelMagnitudesInIsolate(Uint8List bytes) {
  final src = img.decodeImage(bytes);
  if (src == null) {
    throw Exception('Não foi possível decodificar a imagem.');
  }

  final gray = _grayscale(src);
  final w = gray.width;
  final h = gray.height;

  // Mapa de magnitudes normalizado pra [0..255]
  final magnitudes = Uint8List(w * h);

  const gx = [
    [-1, 0, 1],
    [-2, 0, 2],
    [-1, 0, 1],
  ];
  const gy = [
    [-1, -2, -1],
    [0, 0, 0],
    [1, 2, 1],
  ];

  for (int y = 1; y < h - 1; y++) {
    for (int x = 1; x < w - 1; x++) {
      int sumX = 0;
      int sumY = 0;
      for (int j = -1; j <= 1; j++) {
        for (int i = -1; i <= 1; i++) {
          final intensity = gray.getPixel(x + i, y + j).r.toInt();
          sumX += intensity * gx[j + 1][i + 1];
          sumY += intensity * gy[j + 1][i + 1];
        }
      }
      final mag = math.sqrt(sumX * sumX + sumY * sumY).round().clamp(0, 255);
      magnitudes[y * w + x] = mag;
    }
  }

  return SobelMagnitudes(width: w, height: h, magnitudes: magnitudes);
}

/// Aplica threshold sobre magnitudes pré-calculadas e gera PNG.
Uint8List _applyThresholdInIsolate(SobelMagnitudesThresholdArgs args) {
  final w = args.magnitudes.width;
  final h = args.magnitudes.height;
  final mag = args.magnitudes.magnitudes;
  final threshold = args.threshold;

  final out = img.Image(width: w, height: h);
  for (int y = 0; y < h; y++) {
    for (int x = 0; x < w; x++) {
      final value = mag[y * w + x] > threshold ? 255 : 0;
      out.setPixelRgb(x, y, value, value, value);
    }
  }
  return Uint8List.fromList(img.encodePng(out));
}

/// Binarização simples sobre imagem em cinza.
Uint8List _binarizeInIsolate(_BinarizeArgs args) {
  final src = img.decodeImage(args.bytes);
  if (src == null) {
    throw Exception('Não foi possível decodificar a imagem.');
  }

  final out = img.Image(width: src.width, height: src.height);
  for (int y = 0; y < src.height; y++) {
    for (int x = 0; x < src.width; x++) {
      final intensity = src.getPixel(x, y).r.toInt();
      final v = intensity > args.threshold ? 255 : 0;
      out.setPixelRgb(x, y, v, v, v);
    }
  }
  return Uint8List.fromList(img.encodePng(out));
}

/// Helper interno: converte qualquer img.Image em cinza (in-memory).
img.Image _grayscale(img.Image src) {
  final out = img.Image(width: src.width, height: src.height);
  for (int y = 0; y < src.height; y++) {
    for (int x = 0; x < src.width; x++) {
      final p = src.getPixel(x, y);
      final r = p.r.toDouble();
      final g = p.g.toDouble();
      final b = p.b.toDouble();
      final lum = (0.299 * r + 0.587 * g + 0.114 * b).round().clamp(0, 255);
      out.setPixelRgb(x, y, lum, lum, lum);
    }
  }
  return out;
}

// ============================================================
//  Tipos de argumento e resultado para os isolates
// ============================================================

class _SobelArgs {
  final Uint8List bytes;
  final int threshold;
  const _SobelArgs(this.bytes, this.threshold);
}

class _BinarizeArgs {
  final Uint8List bytes;
  final int threshold;
  const _BinarizeArgs(this.bytes, this.threshold);
}

class SobelMagnitudes {
  final int width;
  final int height;
  final Uint8List magnitudes;
  const SobelMagnitudes({
    required this.width,
    required this.height,
    required this.magnitudes,
  });
}

class SobelMagnitudesThresholdArgs {
  final SobelMagnitudes magnitudes;
  final int threshold;
  const SobelMagnitudesThresholdArgs(this.magnitudes, this.threshold);
}
