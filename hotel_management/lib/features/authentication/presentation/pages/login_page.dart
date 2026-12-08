import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';
import 'package:hotel_management/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:hotel_management/features/authentication/presentation/bloc/auth_event.dart';
import 'package:hotel_management/features/authentication/presentation/bloc/auth_state.dart';
import 'package:hotel_management/features/authentication/presentation/widgets/auth_form_shell.dart';
import 'package:hotel_management/shared/enums/user_role.dart';

/// Unified sign-in page supporting both Customer and Hotel Vendor roles.
class LoginPage extends StatefulWidget {
  const LoginPage({
    required this.onNavigateToRegister,
    required this.onNavigateToForgotPassword,
    super.key,
    this.initialRole = UserRole.customer,
  });

  final VoidCallback onNavigateToRegister;
  final ValueChanged<UserRole> onNavigateToForgotPassword;
  final UserRole initialRole;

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

        return AuthFormShell(
          title: isCustomer ? 'Customer Sign In' : 'Hotel Vendor Sign In',
          subtitle: isCustomer
              ? 'Browse hotel menus, order from your table, and track orders.'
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
                  'Vendor accounts are provisioned by your hotel administrator.',
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<UserRole>(
                  segments: const [
                    ButtonSegment<UserRole>(
                      value: UserRole.customer,
                      label: Text('Customer'),
                      icon: Icon(Icons.person_outline),
                    ),
                    ButtonSegment<UserRole>(
                      value: UserRole.hotelVendor,
                      label: Text('Hotel Vendor'),
                      icon: Icon(Icons.storefront_outlined),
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
                AppTextField(
                  label: 'Email',
                  controller: _emailController,
                  hintText: isCustomer
                      ? 'alex@example.com'
                      : 'manager@grandhotel.com',
                  prefixIcon: Icons.email_outlined,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  enabled: !isLoading,
                  validator: (value) {
                    final text = value?.trim() ?? '';
                    if (text.isEmpty || !text.contains('@')) {
                      return 'Enter a valid email address';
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
