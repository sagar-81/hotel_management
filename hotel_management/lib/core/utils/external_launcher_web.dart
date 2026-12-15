import 'package:web/web.dart' as web;

bool openExternalUri(String uriString) {
  web.window.open(uriString, '_self');
  return true;
}
