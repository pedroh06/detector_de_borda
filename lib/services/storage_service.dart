import 'dart:io';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';

/// Salva imagens processadas no diretório de documentos do app.
/// Cada imagem recebe um nome com timestamp pra evitar colisão.
class StorageService {
  /// Salva bytes PNG e retorna o caminho final do arquivo.
  static Future<String> saveProcessedImage(
    Uint8List bytes, {
    required String tag, // ex: "bordas", "cinza", "threshold"
  }) async {
    final dir = await getApplicationDocumentsDirectory();
    final folder = Directory('${dir.path}/detector_bordas');
    if (!await folder.exists()) {
      await folder.create(recursive: true);
    }

    final ts = DateTime.now().millisecondsSinceEpoch;
    final file = File('${folder.path}/${tag}_$ts.png');
    await file.writeAsBytes(bytes);
    return file.path;
  }
}
