import 'package:hotel_management/core/utils/file_downloader_io.dart'
    if (dart.library.js_interop) 'package:hotel_management/core/utils/file_downloader_web.dart'
    as impl;

/// Downloads [content] as a file named [filename] and returns a status label
/// (e.g. file path on native or `'Downloaded'` on web).
Future<String> downloadTextFile({
  required String filename,
  required String content,
  String mimeType = 'image/svg+xml;charset=utf-8',
}) {
  return impl.downloadTextFileImpl(
    filename: filename,
    content: content,
    mimeType: mimeType,
  );
}
