import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/core/utils/app_logger.dart';

/// Global BLoC observer for state transitions and error tracking.
class AppBlocObserver extends BlocObserver {
  const AppBlocObserver(this._logger);

  final AppLogger _logger;

  @override
  void onCreate(BlocBase<dynamic> bloc) {
    super.onCreate(bloc);
    _logger.info('Created ${bloc.runtimeType}', tag: 'BLoC');
  }

  @override
  void onError(BlocBase<dynamic> bloc, Object error, StackTrace stackTrace) {
    _logger.error(
      'Unhandled error in ${bloc.runtimeType}',
      error: error,
      stackTrace: stackTrace,
      tag: 'BLoC',
    );
    super.onError(bloc, error, stackTrace);
  }

  @override
  void onClose(BlocBase<dynamic> bloc) {
    _logger.info('Closed ${bloc.runtimeType}', tag: 'BLoC');
    super.onClose(bloc);
  }
}
