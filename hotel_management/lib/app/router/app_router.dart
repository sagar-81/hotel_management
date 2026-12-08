import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hotel_management/app/router/app_routes.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/features/authentication/domain/entities/auth_user.dart';
import 'package:hotel_management/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:hotel_management/features/authentication/presentation/bloc/auth_event.dart';
import 'package:hotel_management/features/authentication/presentation/bloc/auth_state.dart';
import 'package:hotel_management/shared/enums/user_role.dart';

typedef AuthPageBuilder =
    Widget Function(BuildContext context, String location, AuthBloc authBloc);

typedef RoleShellBuilder =
    Widget Function(
      BuildContext context,
      String location,
      AuthUser user,
      QrDeepLinkData? qrData,
      ValueChanged<String> onNavigate,
      VoidCallback onLogout,
    );

/// Declarative [RouteInformationParser] supporting web URLs and QR deep links.
class AppRouteInformationParser extends RouteInformationParser<Uri> {
  const AppRouteInformationParser();

  @override
  Future<Uri> parseRouteInformation(RouteInformation routeInformation) async {
    return routeInformation.uri;
  }

  @override
  RouteInformation restoreRouteInformation(Uri configuration) {
    return RouteInformation(uri: configuration);
  }
}

/// Centralized role-guarded [RouterDelegate] listening to [AuthBloc].
class AppRouterDelegate extends RouterDelegate<Uri>
    with ChangeNotifier, PopNavigatorRouterDelegateMixin<Uri> {
  AppRouterDelegate({
    required AuthBloc authBloc,
    AuthPageBuilder? authPageBuilder,
    RoleShellBuilder? customerShellBuilder,
    RoleShellBuilder? vendorShellBuilder,
    RoleShellBuilder? adminShellBuilder,
  }) : _authBloc = authBloc,
       _authPageBuilder = authPageBuilder,
       _customerShellBuilder = customerShellBuilder,
       _vendorShellBuilder = vendorShellBuilder,
       _adminShellBuilder = adminShellBuilder {
    _authSub = _authBloc.stream.listen((_) => notifyListeners());
  }

  final AuthBloc _authBloc;
  final AuthPageBuilder? _authPageBuilder;
  final RoleShellBuilder? _customerShellBuilder;
  final RoleShellBuilder? _vendorShellBuilder;
  final RoleShellBuilder? _adminShellBuilder;
  StreamSubscription<AuthState>? _authSub;

  @override
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  Uri _currentUri = Uri(path: AppRoutes.splash);
  QrDeepLinkData? _pendingQrData;

  @override
  Uri get currentConfiguration {
    final effective = _effectivePath();
    return _currentUri.replace(path: effective);
  }

  void navigateTo(String path) {
    final uri = Uri.parse(path);
    _pendingQrData = QrDeepLinkData.tryParse(uri) ?? _pendingQrData;
    _currentUri = uri;
    notifyListeners();
  }

  @override
  Future<void> setNewRoutePath(Uri configuration) async {
    _pendingQrData = QrDeepLinkData.tryParse(configuration) ?? _pendingQrData;
    _currentUri = configuration;
    notifyListeners();
  }

  String _effectivePath() {
    final rawPath = _currentUri.path.isEmpty
        ? AppRoutes.splash
        : _currentUri.path;
    final redirect = AppRouteGuard.resolveRedirect(
      location: rawPath,
      authState: _authBloc.state,
    );
    return redirect ?? rawPath;
  }

  @override
  Widget build(BuildContext context) {
    final path = _effectivePath();
    final state = _authBloc.state;

    final Widget screen = _buildScreen(context, path, state);

    return Navigator(
      key: navigatorKey,
      pages: [MaterialPage<void>(key: ValueKey<String>(path), child: screen)],
      onDidRemovePage: (page) {},
    );
  }

  Widget _buildScreen(BuildContext context, String path, AuthState state) {
    if (path == AppRoutes.splash && state is AuthInitial) {
      return const Scaffold(
        body: AppLoadingIndicator(message: 'Restoring HotelFlow session...'),
      );
    }

    if (AppRoutes.isQrRoute(path)) {
      final qr = QrDeepLinkData.tryParse(_currentUri) ?? _pendingQrData;
      return _QrLandingPlaceholder(
        qrData: qr,
        isAuthenticated: state is AuthAuthenticated,
        onContinue: () => navigateTo(
          state is AuthAuthenticated ? AppRoutes.customerMenu : AppRoutes.login,
        ),
      );
    }

    if (AppRoutes.isAuthRoute(path)) {
      if (_authPageBuilder != null) {
        return _authPageBuilder(context, path, _authBloc);
      }
      return _AuthPlaceholderScreen(
        location: path,
        onSignInCustomer: () => _authBloc.add(
          const AuthLoginRequested(
            email: 'customer@hotelflow.app',
            password: 'password123',
            role: UserRole.customer,
          ),
        ),
        onSignInVendor: () => _authBloc.add(
          const AuthLoginRequested(
            email: 'vendor@hotelflow.app',
            password: 'password123',
            role: UserRole.hotelVendor,
          ),
        ),
      );
    }

    if (state is AuthAuthenticated) {
      if (AppRoutes.isCustomerRoute(path)) {
        if (_customerShellBuilder != null) {
          return _customerShellBuilder(
            context,
            path,
            state.user,
            _pendingQrData,
            navigateTo,
            () => _authBloc.add(const AuthLogoutRequested()),
          );
        }
        return _RolePlaceholderScreen(
          title: 'Customer Portal',
          subtitle: 'Signed in as ${state.user.fullName} ($path)',
          onLogout: () => _authBloc.add(const AuthLogoutRequested()),
        );
      }

      if (AppRoutes.isVendorRoute(path)) {
        if (_vendorShellBuilder != null) {
          return _vendorShellBuilder(
            context,
            path,
            state.user,
            _pendingQrData,
            navigateTo,
            () => _authBloc.add(const AuthLogoutRequested()),
          );
        }
        return _RolePlaceholderScreen(
          title: 'Hotel Vendor Portal',
          subtitle: 'Signed in as ${state.user.fullName} ($path)',
          onLogout: () => _authBloc.add(const AuthLogoutRequested()),
        );
      }

      if (AppRoutes.isAdminRoute(path)) {
        if (_adminShellBuilder != null) {
          return _adminShellBuilder(
            context,
            path,
            state.user,
            _pendingQrData,
            navigateTo,
            () => _authBloc.add(const AuthLogoutRequested()),
          );
        }
        return _RolePlaceholderScreen(
          title: 'Super Admin Portal',
          subtitle: 'Signed in as ${state.user.fullName} ($path)',
          onLogout: () => _authBloc.add(const AuthLogoutRequested()),
        );
      }
    }

    return _NotFoundScreen(
      path: path,
      onGoHome: () => navigateTo(
        state is AuthAuthenticated
            ? AppRoutes.homeForRole(state.user.role)
            : AppRoutes.login,
      ),
    );
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}

class _AuthPlaceholderScreen extends StatelessWidget {
  const _AuthPlaceholderScreen({
    required this.location,
    required this.onSignInCustomer,
    required this.onSignInVendor,
  });

  final String location;
  final VoidCallback onSignInCustomer;
  final VoidCallback onSignInVendor;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('HotelFlow Sign In')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Route: $location'),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: onSignInCustomer,
                child: const Text('Demo Customer Login'),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: onSignInVendor,
                child: const Text('Demo Vendor Login'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RolePlaceholderScreen extends StatelessWidget {
  const _RolePlaceholderScreen({
    required this.title,
    required this.subtitle,
    required this.onLogout,
  });

  final String title;
  final String subtitle;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            onPressed: onLogout,
            icon: const Icon(Icons.logout),
            tooltip: 'Sign out',
          ),
        ],
      ),
      body: Center(child: Text(subtitle)),
    );
  }
}

class _QrLandingPlaceholder extends StatelessWidget {
  const _QrLandingPlaceholder({
    required this.qrData,
    required this.isAuthenticated,
    required this.onContinue,
  });

  final QrDeepLinkData? qrData;
  final bool isAuthenticated;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('QR Table Ordering')),
      body: AppEmptyState(
        icon: Icons.qr_code_2,
        title: qrData == null
            ? 'Invalid QR Code'
            : 'Table ${qrData!.tableId} • ${qrData!.hotelId}',
        message: isAuthenticated
            ? 'Tap below to browse this hotel menu.'
            : 'Sign in as a customer to start ordering from this table.',
        actionLabel: isAuthenticated ? 'Open Menu' : 'Sign In to Order',
        onAction: onContinue,
      ),
    );
  }
}

class _NotFoundScreen extends StatelessWidget {
  const _NotFoundScreen({required this.path, required this.onGoHome});

  final String path;
  final VoidCallback onGoHome;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppEmptyState(
        icon: Icons.explore_off_outlined,
        title: 'Page not found',
        message: 'No route matched "$path".',
        actionLabel: 'Back to Home',
        onAction: onGoHome,
      ),
    );
  }
}
