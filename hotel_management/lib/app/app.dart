import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/app/router/app_router.dart';
import 'package:hotel_management/app/router/app_routes.dart';
import 'package:hotel_management/core/config/app_flavor.dart';
import 'package:hotel_management/core/localization/app_localizations.dart';
import 'package:hotel_management/core/localization/locale_cubit.dart';
import 'package:hotel_management/core/theme/app_theme.dart';
import 'package:hotel_management/features/admin/presentation/pages/admin_shell.dart';
import 'package:hotel_management/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:hotel_management/features/authentication/presentation/bloc/auth_event.dart';
import 'package:hotel_management/features/authentication/presentation/pages/customer_register_page.dart';
import 'package:hotel_management/features/authentication/presentation/pages/forgot_password_page.dart';
import 'package:hotel_management/features/authentication/presentation/pages/login_page.dart';
import 'package:hotel_management/features/customer/home/presentation/pages/customer_shell.dart';
import 'package:hotel_management/features/hotel_vendor/dashboard/presentation/pages/vendor_shell.dart';
import 'package:hotel_management/shared/enums/user_role.dart';

/// Root widget of the HotelFlow application.
class HotelFlowApp extends StatefulWidget {
  const HotelFlowApp({this.flavor = AppFlavor.all, super.key});

  final AppFlavor flavor;

  @override
  State<HotelFlowApp> createState() => _HotelFlowAppState();
}

class _HotelFlowAppState extends State<HotelFlowApp> {
  late final AuthBloc _authBloc;
  late final AppRouterDelegate _routerDelegate;
  static const _routeInformationParser = AppRouteInformationParser();
  late UserRole _forgotPasswordRole;

  @override
  void initState() {
    super.initState();
    AppFlavorConfig.current = widget.flavor;
    _forgotPasswordRole = AppFlavorConfig.defaultRole;
    _authBloc = sl<AuthBloc>()..add(const AuthCheckRequested());
    _routerDelegate = AppRouterDelegate(
      authBloc: _authBloc,
      authPageBuilder: _buildAuthPage,
      customerShellBuilder:
          (context, location, user, qrData, onNavigate, onLogout) {
            return CustomerShell(
              location: location,
              user: user,
              qrData: qrData,
              onNavigate: onNavigate,
              onLogout: onLogout,
            );
          },
      vendorShellBuilder:
          (context, location, user, qrData, onNavigate, onLogout) {
            return VendorShell(
              location: location,
              user: user,
              onNavigate: onNavigate,
              onLogout: onLogout,
            );
          },
      adminShellBuilder:
          (context, location, user, qrData, onNavigate, onLogout) {
            return AdminShell(
              location: location,
              user: user,
              onNavigate: onNavigate,
              onLogout: onLogout,
            );
          },
    );
  }

  Widget _buildAuthPage(
    BuildContext context,
    String location,
    AuthBloc authBloc,
  ) {
    return switch (location) {
      AppRoutes.customerRegister => CustomerRegisterPage(
        onNavigateToLogin: () => _routerDelegate.navigateTo(AppRoutes.login),
      ),
      AppRoutes.forgotPassword => ForgotPasswordPage(
        role: _forgotPasswordRole,
        onBackToLogin: () => _routerDelegate.navigateTo(AppRoutes.login),
      ),
      _ => LoginPage(
        initialRole: AppFlavorConfig.lockRoleToFlavor
            ? AppFlavorConfig.defaultRole
            : _forgotPasswordRole,
        lockRole: AppFlavorConfig.lockRoleToFlavor,
        onScanQrRoute: _routerDelegate.navigateTo,
        onNavigateToRegister: () =>
            _routerDelegate.navigateTo(AppRoutes.customerRegister),
        onNavigateToForgotPassword: (role) {
          setState(() => _forgotPasswordRole = role);
          _routerDelegate.navigateTo(AppRoutes.forgotPassword);
        },
      ),
    };
  }

  @override
  void dispose() {
    _routerDelegate.dispose();
    _authBloc.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>.value(value: _authBloc),
        BlocProvider<LocaleCubit>(create: (_) => LocaleCubit()),
      ],
      child: BlocBuilder<LocaleCubit, Locale>(
        builder: (context, locale) {
          return MaterialApp.router(
            title: AppFlavorConfig.appTitle,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            routerDelegate: _routerDelegate,
            routeInformationParser: _routeInformationParser,
          );
        },
      ),
    );
  }
}
