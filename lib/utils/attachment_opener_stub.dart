import 'dart:typed_data';

Future<void> openAttachmentBytes({
  required Uint8List bytes,
  required String fileName,
  required String mimeType,
  bool forceDownload = false,
}) async {
  throw UnsupportedError('Anhang-Öffner auf dieser Plattform nicht verfügbar.');
}
