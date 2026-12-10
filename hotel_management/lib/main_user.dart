import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/app/app.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/config/app_flavor.dart';
import 'package:hotel_management/core/utils/app_bloc_observer.dart';
import 'package:hotel_management/core/utils/app_logger.dart';

/// Dedicated Customer / User App entrypoint.
/// Build with: `flutter build <platform> -t lib/main_user.dart`
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppFlavorConfig.current = AppFlavor.customer;
  await initDependencies();
  Bloc.observer = AppBlocObserver(sl<AppLogger>());
  runApp(const HotelFlowApp(flavor: AppFlavor.customer));
}
