import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/app/router/app_routes.dart';
import 'package:hotel_management/core/localization/app_localizations.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';
import 'package:hotel_management/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:hotel_management/features/authentication/presentation/bloc/auth_event.dart';
import 'package:hotel_management/features/authentication/presentation/bloc/auth_state.dart';
import 'package:hotel_management/features/authentication/presentation/widgets/auth_form_shell.dart';
import 'package:hotel_management/features/customer/home/presentation/pages/qr_scanner_page.dart';
import 'package:hotel_management/shared/enums/user_role.dart';

/// Unified sign-in page supporting both Customer and Hotel Vendor roles.
class LoginPage extends StatefulWidget {
  const LoginPage({
    required this.onNavigateToRegister,
    required this.onNavigateToForgotPassword,
    super.key,
    this.initialRole = UserRole.customer,
    this.lockRole = false,
    this.onScanQrRoute,
  });

  final VoidCallback onNavigateToRegister;
  final ValueChanged<UserRole> onNavigateToForgotPassword;
  final UserRole initialRole;
  final bool lockRole;
  final ValueChanged<String>? onScanQrRoute;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  late UserRole _selectedRole;

  @override
  void initState() {
    super.initState();
    _selectedRole = widget.initialRole;
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    context.read<AuthBloc>().add(
      AuthLoginRequested(
        email: _emailController.text.trim(),
        password: _passwordController.text,
        role: _selectedRole,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is AuthError) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: AppColors.error,
              ),
            );
        } else if (state is AuthUnauthenticated && state.message != null) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(state.message!)));
        }
      },
      builder: (context, state) {
        final isLoading = state is AuthLoading;
        final isCustomer = _selectedRole == UserRole.customer;
        final isAdmin = _selectedRole == UserRole.superAdmin;

        return AuthFormShell(
          title: isCustomer
              ? context.tr('customer_sign_in')
              : isAdmin
              ? context.tr('admin_sign_in')
              : context.tr('vendor_sign_in'),
          subtitle: isCustomer
              ? 'Browse hotel menus, order from your table, and track orders.'
              : isAdmin
              ? 'Manage all hotels, orders, tables, payments, and subscriptions.'
              : 'Manage your hotel menu, QR tables, orders, and daily sales.',
          footer: isCustomer
              ? Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text("Don't have an account?"),
                    TextButton(
                      onPressed: isLoading ? null : widget.onNavigateToRegister,
                      child: const Text('Create account'),
                    ),
                  ],
                )
              : Text(
                  isAdmin
                      ? 'Platform Super Admin access.'
                      : 'Vendor accounts are provisioned by your hotel administrator.',
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!widget.lockRole) ...[
                  SegmentedButton<UserRole>(
                    segments: [
                      ButtonSegment<UserRole>(
                        value: UserRole.customer,
                        label: Text(context.tr('customer')),
                        icon: const Icon(Icons.person_outline),
                      ),
                      ButtonSegment<UserRole>(
                        value: UserRole.hotelVendor,
                        label: Text(context.tr('vendor')),
                        icon: const Icon(Icons.storefront_outlined),
                      ),
                      ButtonSegment<UserRole>(
                        value: UserRole.superAdmin,
                        label: Text(context.tr('admin')),
                        icon: const Icon(Icons.admin_panel_settings_outlined),
                      ),
                    ],
                    selected: {_selectedRole},
                    onSelectionChanged: isLoading
                        ? null
                        : (selection) {
                            setState(() => _selectedRole = selection.first);
                          },
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],
                if (isCustomer && widget.onScanQrRoute != null) ...[
                  AppButton(
                    label: 'Scan Table QR (Order Without Login)',
                    icon: Icons.qr_code_scanner_rounded,
                    onPressed: () async {
                      final scanned = await Navigator.of(context).push<String>(
                        MaterialPageRoute<String>(
                          builder: (_) => const QrScannerPage(),
                        ),
                      );
                      if (scanned == null || scanned.trim().isEmpty) return;
                      final trimmed = scanned.trim();
                      final uri = Uri.tryParse(trimmed);
                      String route = '${AppRoutes.qrPrefix}/$trimmed';
                      if (uri != null) {
                        if (uri.fragment.isNotEmpty) {
                          final fragPath = uri.fragment.startsWith('/')
                              ? uri.fragment
                              : '/${uri.fragment}';
                          if (AppRoutes.isQrRoute(fragPath)) {
                            route = fragPath;
                          }
                        } else if (AppRoutes.isQrRoute(uri.path)) {
                          route = uri.path;
                        }
                      }
                      widget.onScanQrRoute!(route);
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      const Expanded(child: Divider()),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          'OR sign in for order history',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      const Expanded(child: Divider()),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                AppTextField(
                  label: 'Email or Mobile Number',
                  controller: _emailController,
                  hintText: isCustomer
                      ? 'alex@example.com or 9876543210'
                      : isAdmin
                      ? 'admin@hotelflow.local or 9876543210'
                      : 'Email or 10-digit mobile number',
                  prefixIcon: Icons.account_circle_outlined,
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [
                    AutofillHints.username,
                    AutofillHints.email,
                    AutofillHints.telephoneNumber,
                  ],
                  enabled: !isLoading,
                  validator: (value) {
                    final text = value?.trim() ?? '';
                    if (text.isEmpty) {
                      return 'Enter your email or 10-digit mobile number';
                    }
                    if (text.contains('@')) {
                      if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(text)) {
                        return 'Enter a valid email address';
                      }
                      return null;
                    }
                    final digits = text.replaceAll(RegExp(r'\D'), '');
                    if (digits.length < 10 || digits.length > 15) {
                      return 'Enter a valid email or 10-digit mobile number';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  label: 'Password',
                  controller: _passwordController,
                  hintText: 'Enter your password',
                  prefixIcon: Icons.lock_outline,
                  isPassword: true,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.password],
                  enabled: !isLoading,
                  onFieldSubmitted: (_) => _submit(),
                  validator: (value) {
                    if ((value ?? '').length < 6) {
                      return 'Password must be at least 6 characters';
                    }
                    return null;
                  },
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: isLoading
                        ? null
                        : () =>
                              widget.onNavigateToForgotPassword(_selectedRole),
                    child: const Text('Forgot password?'),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                AppButton(
                  label: isCustomer
                      ? 'Sign In as Customer'
                      : 'Sign In as Vendor',
                  isLoading: isLoading,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
