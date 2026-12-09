import 'dart:io';
import 'dart:typed_data';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

Future<void> openAttachmentBytes({
  required Uint8List bytes,
  required String fileName,
  required String mimeType,
  bool forceDownload = false,
}) async {
  final dir = forceDownload
      ? (await getDownloadsDirectory() ?? await getTemporaryDirectory())
      : await getTemporaryDirectory();
  final safeName = fileName.replaceAll(RegExp(r'[/\\:*?"<>|]'), '_').trim();
  final finalName = safeName.isEmpty ? 'attachment' : safeName;
  final filePath = p.join(dir.path, finalName);

  final file = File(filePath);
  await file.writeAsBytes(bytes, flush: true);

  if (forceDownload) return;

  final result = await OpenFilex.open(filePath, type: mimeType);
  if (result.type != ResultType.done) {
    throw Exception(
      result.message.isNotEmpty
          ? result.message
          : 'Datei konnte nicht geöffnet werden.',
    );
  }
}
