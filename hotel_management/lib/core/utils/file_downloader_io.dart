import 'dart:io';

Future<String> downloadTextFileImpl({
  required String filename,
  required String content,
  required String mimeType,
}) async {
  final file = File('${Directory.systemTemp.path}/$filename');
  await file.writeAsString(content);
  return 'Saved to ${file.path}';
}
