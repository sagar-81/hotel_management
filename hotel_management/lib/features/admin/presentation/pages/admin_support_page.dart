import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/utils/input_validators.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';
import 'package:hotel_management/features/support/data/datasources/support_remote_datasource.dart';
import 'package:hotel_management/features/support/data/models/support_models.dart';
import 'package:hotel_management/features/support/presentation/bloc/live_chat_cubit.dart';
import 'package:hotel_management/features/support/presentation/widgets/live_chat_panel.dart';

class AdminSupportPage extends StatefulWidget {
  const AdminSupportPage({super.key});

  @override
  State<AdminSupportPage> createState() => _AdminSupportPageState();
}

class _AdminSupportPageState extends State<AdminSupportPage> {
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _hoursCtrl = TextEditingController();
  List<ChatTicketItem> _chats = const [];
  ChatTicketItem? _selectedChat;
  bool _savingContact = false;

  SupportRemoteDataSource get _ds => sl<SupportRemoteDataSource>();

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  Future<void> _loadInitial() async {
    try {
      final contact = await _ds.fetchAdminPlatformContact();
      _emailCtrl.text = contact.supportEmail ?? '';
      _phoneCtrl.text = contact.supportPhone ?? '';
      _hoursCtrl.text = contact.supportHours ?? '';
    } catch (_) {}

    try {
      final chats = await _ds.fetchAdminVendorChats();
      if (mounted) {
        setState(() {
          _chats = chats;
          if (chats.isNotEmpty && _selectedChat == null) {
            _selectedChat = chats.first;
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _saveContact() async {
    final email = _emailCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    if (email.isNotEmpty && !AppInputValidators.isValidEmail(email)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid Support Email.')),
      );
      return;
    }
    if (phone.isNotEmpty && !AppInputValidators.isValidPhone10(phone)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Support Phone must be a 10-digit mobile number.'),
        ),
      );
      return;
    }

    setState(() => _savingContact = true);
    try {
      await _ds.updateAdminPlatformContact({
        'supportEmail': _emailCtrl.text.trim(),
        'supportPhone': _phoneCtrl.text.trim(),
        'supportHours': _hoursCtrl.text.trim(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Platform contact shared with vendors')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save contact: ${formatErrorMessage(e)}')),
        );
      }
    } finally {
      if (mounted) setState(() => _savingContact = false);
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _hoursCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Main Admin Contact (Visible to Hotel Vendors)',
                  style: textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  children: [
                    SizedBox(
                      width: 240,
                      child: AppTextField(
                        controller: _emailCtrl,
                        label: 'Support Email',
                        keyboardType: TextInputType.emailAddress,
                      ),
                    ),
                    SizedBox(
                      width: 200,
                      child: AppTextField(
                        controller: _phoneCtrl,
                        label: 'Support Phone (10 digits)',
                        keyboardType: TextInputType.phone,
                        inputFormatters: AppInputValidators.phoneFormatters,
                        maxLength: 10,
                      ),
                    ),
                    SizedBox(
                      width: 200,
                      child: AppTextField(
                        controller: _hoursCtrl,
                        label: 'Support Hours',
                      ),
                    ),
                    AppButton(
                      label: _savingContact ? 'Saving...' : 'Save Contact',
                      fullWidth: false,
                      onPressed: _savingContact ? null : _saveContact,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: Row(
              children: [
                SizedBox(
                  width: 260,
                  child: AppCard(
                    child: _chats.isEmpty
                        ? const Center(child: Text('No hotel chats yet'))
                        : ListView.builder(
                            itemCount: _chats.length,
                            itemBuilder: (ctx, i) {
                              final c = _chats[i];
                              return ListTile(
                                selected: _selectedChat?.id == c.id,
                                title: Text(c.hotelName ?? c.subject),
                                subtitle: Text(c.status),
                                onTap: () => setState(() => _selectedChat = c),
                              );
                            },
                          ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: AppCard(
                    padding: EdgeInsets.zero,
                    child: _selectedChat == null
                        ? const Center(
                            child: Text('Select a hotel chat to reply'),
                          )
                        : BlocProvider<LiveChatCubit>(
                            create: (_) => sl<LiveChatCubit>(),
                            child: LiveChatPanel(
                              currentUserRole: 'ADMIN',
                              title:
                                  'Chat with ${_selectedChat!.hotelName ?? 'Hotel'}',
                              messagesEndpoint:
                                  '${ApiEndpoints.adminChats}/${_selectedChat!.id}/messages',
                              sendEndpoint:
                                  '${ApiEndpoints.adminChats}/${_selectedChat!.id}/messages',
                              markReadEndpoint:
                                  '${ApiEndpoints.adminChats}/${_selectedChat!.id}/read',
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
