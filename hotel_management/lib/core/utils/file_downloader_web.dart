import 'dart:js_interop';
// ignore: depend_on_referenced_packages
import 'package:web/web.dart' as web;

Future<String> downloadTextFileImpl({
  required String filename,
  required String content,
  required String mimeType,
}) async {
  final blob = web.Blob(
    <JSAny>[content.toJS].toJS,
    web.BlobPropertyBag(type: mimeType),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.document.createElement('a') as web.HTMLAnchorElement
    ..href = url
    ..download = filename
    ..style.display = 'none';
  web.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  web.URL.revokeObjectURL(url);
  return 'Downloaded $filename';
}
