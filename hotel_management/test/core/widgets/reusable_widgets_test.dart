import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_theme.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_dialog.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';

void main() {
  Widget wrap(Widget child) {
    return MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(body: child),
    );
  }

  group('AppTheme', () {
    test('uses Material 3 and HotelFlow blue palette', () {
      final theme = AppTheme.lightTheme;
      expect(theme.useMaterial3, isTrue);
      expect(theme.colorScheme.primary, AppColors.primary);
      expect(theme.colorScheme.secondary, AppColors.secondary);
      expect(theme.scaffoldBackgroundColor, AppColors.background);
      expect(theme.colorScheme.surface, AppColors.surface);
      expect(theme.colorScheme.error, AppColors.error);
    });
  });

  group('Reusable widgets', () {
    testWidgets('AppButton shows spinner when loading and disables tap', (
      tester,
    ) async {
      var tapped = false;
      await tester.pumpWidget(
        wrap(
          AppButton(
            label: 'Sign In',
            isLoading: true,
            onPressed: () => tapped = true,
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byType(ElevatedButton));
      expect(tapped, isFalse);
    });

    testWidgets('AppTextField toggles password visibility', (tester) async {
      await tester.pumpWidget(
        wrap(const AppTextField(label: 'Password', isPassword: true)),
      );

      expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);
      await tester.tap(find.byIcon(Icons.visibility_outlined));
      await tester.pump();
      expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
    });

    testWidgets('AppCard handles tap and renders child', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        wrap(
          AppCard(onTap: () => tapped = true, child: const Text('Room 101')),
        ),
      );

      await tester.tap(find.text('Room 101'));
      expect(tapped, isTrue);
    });

    testWidgets('AppErrorState invokes retry callback', (tester) async {
      var retried = false;
      await tester.pumpWidget(
        wrap(
          AppErrorState(
            message: 'Failed to load orders',
            onRetry: () => retried = true,
          ),
        ),
      );

      await tester.tap(find.text('Try again'));
      expect(retried, isTrue);
    });

    testWidgets('AppLoadingIndicator and AppStatusBadge render', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          const Column(
            children: [
              AppLoadingIndicator(message: 'Loading...'),
              AppStatusBadge(label: 'Completed', tone: AppStatusTone.success),
            ],
          ),
        ),
      );

      expect(find.text('Loading...'), findsOneWidget);
      expect(find.text('Completed'), findsOneWidget);
    });

    testWidgets('AppDialog.showConfirmation returns true on confirm', (
      tester,
    ) async {
      bool? confirmed;
      await tester.pumpWidget(
        wrap(
          Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                confirmed = await AppDialog.showConfirmation(
                  context,
                  title: 'Sign out',
                  message: 'Are you sure?',
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();

      expect(confirmed, isTrue);
    });
  });
}
