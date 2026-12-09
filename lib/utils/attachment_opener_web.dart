import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

Future<void> openAttachmentBytes({
  required Uint8List bytes,
  required String fileName,
  required String mimeType,
  bool forceDownload = false,
}) async {
  final blob = web.Blob(
    <JSAny>[bytes.toJS].toJS,
    web.BlobPropertyBag(type: mimeType),
  );
  final blobUrl = web.URL.createObjectURL(blob);

  final isPreviewable =
      !forceDownload &&
      (mimeType.startsWith('image/') ||
          mimeType == 'application/pdf' ||
          mimeType.startsWith('text/'));

  if (isPreviewable) {
    final opened = web.window.open(blobUrl, '_blank');
    if (opened == null) {
      _triggerDownload(blobUrl, fileName);
    }
  } else {
    _triggerDownload(blobUrl, fileName);
  }

  Timer(const Duration(seconds: 60), () {
    web.URL.revokeObjectURL(blobUrl);
  });
}

void _triggerDownload(String blobUrl, String fileName) {
  final anchor = web.document.createElement('a') as web.HTMLAnchorElement;
  anchor.href = blobUrl;
  anchor.download = fileName;
  anchor.style.display = 'none';
  web.document.body?.appendChild(anchor);
  anchor.click();
  anchor.remove();
}
