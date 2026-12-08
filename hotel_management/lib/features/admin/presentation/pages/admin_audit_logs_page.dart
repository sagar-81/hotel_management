import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/features/admin/presentation/bloc/admin_dashboard_cubit.dart';

class AdminAuditLogsPage extends StatefulWidget {
  const AdminAuditLogsPage({super.key});

  @override
  State<AdminAuditLogsPage> createState() => _AdminAuditLogsPageState();
}

class _AdminAuditLogsPageState extends State<AdminAuditLogsPage> {
  @override
  void initState() {
    super.initState();
    context.read<AdminDashboardCubit>().loadAuditLogs();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return BlocBuilder<AdminDashboardCubit, AdminDashboardState>(
      builder: (context, state) {
        if (state.isLoading && state.auditLogs.isEmpty) {
          return const AppLoadingIndicator(message: 'Loading audit logs...');
        }
        if (state.errorMessage != null && state.auditLogs.isEmpty) {
          return AppEmptyState(
            icon: Icons.error_outline,
            title: 'Unable to load audit logs',
            message: state.errorMessage!,
            actionLabel: 'Retry',
            onAction: () =>
                context.read<AdminDashboardCubit>().loadAuditLogs(),
          );
        }
        if (state.auditLogs.isEmpty) {
          return const AppEmptyState(
            icon: Icons.history_outlined,
            title: 'No audit logs yet',
            message: 'Administrative actions will appear here automatically.',
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(AppSpacing.md),
          itemCount: state.auditLogs.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
          itemBuilder: (context, index) {
            final log = state.auditLogs[index];
            return AppCard(
              child: ListTile(
                leading: const Icon(Icons.security_outlined),
                title: Text(log.action, style: textTheme.titleSmall),
                subtitle: Text(
                  '${log.targetType} ${log.targetId ?? ''} • ${log.adminEmail ?? 'System'}',
                ),
                trailing: Text(
                  log.createdAt,
                  style: textTheme.bodySmall,
                ),
              ),
            );
          },
        );
      },
    );
  }
}
