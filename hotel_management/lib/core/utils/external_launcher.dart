import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'external_launcher_stub.dart'
    if (dart.library.js_interop) 'external_launcher_web.dart' as impl;

/// Launches `tel:` / `mailto:` / `https:` links on Web and copies + notifies
/// as a clean fallback on platforms without a URL launcher plugin.
Future<void> launchExternalContact(
  BuildContext context, {
  required String uriString,
  required String displayValue,
}) async {
  final launched = impl.openExternalUri(uriString);
  if (!launched) {
    await Clipboard.setData(ClipboardData(text: displayValue));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Copied $displayValue to clipboard')),
      );
    }
  }
}
