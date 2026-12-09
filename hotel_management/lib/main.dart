import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/app/app.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/utils/app_bloc_observer.dart';
import 'package:hotel_management/core/utils/app_logger.dart';
import 'package:hotel_management/firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initDependencies();
  Bloc.observer = AppBlocObserver(sl<AppLogger>());
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
);
  runApp(const HotelFlowApp());
}
