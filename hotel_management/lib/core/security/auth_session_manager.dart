import 'dart:async';

/// Broadcasts global unauthorized (HTTP 401) events so the UI/AuthBloc can
/// clear local credentials and redirect to login immediately.
class AuthSessionManager {
  final StreamController<void> _unauthorizedController =
      StreamController<void>.broadcast();

  Stream<void> get onUnauthorized => _unauthorizedController.stream;

  void notifyUnauthorized() {
    if (!_unauthorizedController.isClosed) {
      _unauthorizedController.add(null);
    }
  }

  Future<void> dispose() async {
    await _unauthorizedController.close();
  }
}
