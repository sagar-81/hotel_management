import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_svg_icon.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';
import 'package:hotel_management/features/support/data/datasources/support_remote_datasource.dart';
import 'package:hotel_management/features/support/data/models/support_models.dart';
import 'package:hotel_management/features/support/presentation/bloc/live_chat_cubit.dart';
import 'package:hotel_management/core/utils/external_launcher.dart';
import 'package:hotel_management/features/support/presentation/widgets/live_chat_panel.dart';

class VendorSupportPage extends StatefulWidget {
  const VendorSupportPage({super.key});

  @override
  State<VendorSupportPage> createState() => _VendorSupportPageState();
}

class _VendorSupportPageState extends State<VendorSupportPage> {
  SupportRemoteDataSource get _ds => sl<SupportRemoteDataSource>();

  PlatformContactInfo? _platformContact;
  List<ChatTicketItem> _customerTickets = const [];
  ChatTicketItem? _selectedTicket;
  List<HotelFaqItem> _faqs = const [];
  List<CustomerFeedbackItem> _feedbackList = const [];

  final _termsCtrl = TextEditingController();
  final _privacyCtrl = TextEditingController();
  final _faqQCtrl = TextEditingController();
  final _faqACtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    try {
      final contact = await _ds.fetchVendorPlatformContact();
      if (mounted) setState(() => _platformContact = contact);
    } catch (_) {}

    try {
      final tickets = await _ds.fetchVendorCustomerTickets();
      if (mounted) {
        setState(() {
          _customerTickets = tickets;
          if (tickets.isNotEmpty && _selectedTicket == null) {
            _selectedTicket = tickets.first;
          }
        });
      }
    } catch (_) {}

    try {
      final faqs = await _ds.fetchVendorFaqs();
      final feedback = await _ds.fetchVendorFeedback();
      if (mounted) {
        setState(() {
          _faqs = faqs;
          _feedbackList = feedback;
        });
      }
    } catch (_) {}

    try {
      final policies = await _ds.fetchVendorPolicies();
      if (mounted) {
        _termsCtrl.text = policies.termsAndConditions ?? '';
        _privacyCtrl.text = policies.privacyPolicy ?? '';
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _termsCtrl.dispose();
    _privacyCtrl.dispose();
    _faqQCtrl.dispose();
    _faqACtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Column(
        children: [
          const TabBar(
            tabs: [
              Tab(text: 'Customer Chat'),
              Tab(text: 'Main Admin Chat'),
              Tab(text: 'FAQs & Feedback'),
              Tab(text: 'Terms & Privacy'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _buildCustomerChatTab(),
                _buildAdminChatTab(),
                _buildFaqsFeedbackTab(),
                _buildPoliciesTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomerChatTab() {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          SizedBox(
            width: 240,
            child: AppCard(
              child: _customerTickets.isEmpty
                  ? const Center(child: Text('No customer support chats'))
                  : ListView.builder(
                      itemCount: _customerTickets.length,
                      itemBuilder: (ctx, i) {
                        final t = _customerTickets[i];
                        return ListTile(
                          selected: _selectedTicket?.id == t.id,
                          title: Text(t.subject),
                          subtitle: Text(t.status),
                          onTap: () => setState(() => _selectedTicket = t),
                        );
                      },
                    ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: AppCard(
              padding: EdgeInsets.zero,
              child: _selectedTicket == null
                  ? const Center(child: Text('Select a customer ticket'))
                  : BlocProvider<LiveChatCubit>(
                      create: (_) => sl<LiveChatCubit>(),
                      child: LiveChatPanel(
                        currentUserRole: 'HOTEL_VENDOR',
                        title: _selectedTicket!.subject,
                        messagesEndpoint:
                            '${ApiEndpoints.vendorSupportTickets}/${_selectedTicket!.id}/messages',
                        sendEndpoint:
                            '${ApiEndpoints.vendorSupportTickets}/${_selectedTicket!.id}/messages',
                        markReadEndpoint:
                            '${ApiEndpoints.vendorSupportTickets}/${_selectedTicket!.id}/read',
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdminChatTab() {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        children: [
          AppCard(
            child: ListTile(
              leading: const Icon(Icons.support_agent),
              title: const Text('Main Admin Support Contact'),
              subtitle: Text(
                'Email: ${_platformContact?.supportEmail ?? 'Not set'}  •  Phone: ${_platformContact?.supportPhone ?? 'Not set'}',
              ),
              trailing: (_platformContact?.supportPhone != null &&
                      _platformContact!.supportPhone!.trim().isNotEmpty)
                  ? FilledButton.icon(
                      onPressed: () => launchExternalContact(
                        context,
                        uriString: 'tel:${_platformContact!.supportPhone!.trim()}',
                        displayValue: _platformContact!.supportPhone!.trim(),
                      ),
                      icon: const Icon(Icons.call_rounded, size: 18),
                      label: const Text('Call'),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: AppCard(
              padding: EdgeInsets.zero,
              child: BlocProvider<LiveChatCubit>(
                create: (_) => sl<LiveChatCubit>(),
                child: const LiveChatPanel(
                  currentUserRole: 'HOTEL_VENDOR',
                  title: 'Live Chat with Main Admin',
                  messagesEndpoint: ApiEndpoints.vendorAdminChatMessages,
                  sendEndpoint: ApiEndpoints.vendorAdminChatMessages,
                  markReadEndpoint: ApiEndpoints.vendorAdminChatRead,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showEditFaqDialog(HotelFaqItem faq) async {
    final qCtrl = TextEditingController(text: faq.question);
    final aCtrl = TextEditingController(text: faq.answer);
    String? dialogErr;
    bool saving = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Edit FAQ'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (dialogErr != null) ...[
                  Text(
                    dialogErr!,
                    style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                ],
                AppTextField(controller: qCtrl, label: 'Question *'),
                const SizedBox(height: AppSpacing.sm),
                AppTextField(
                  controller: aCtrl,
                  label: 'Answer *',
                  maxLines: 3,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (qCtrl.text.trim().isEmpty ||
                          aCtrl.text.trim().isEmpty) {
                        setDialogState(
                          () => dialogErr = 'Question and Answer are required.',
                        );
                        return;
                      }
                      setDialogState(() {
                        saving = true;
                        dialogErr = null;
                      });
                      try {
                        await _ds.updateVendorFaq(faq.id, {
                          'question': qCtrl.text.trim(),
                          'answer': aCtrl.text.trim(),
                        });
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        await _loadAll();
                      } catch (e) {
                        if (ctx.mounted) {
                          setDialogState(() {
                            saving = false;
                            dialogErr = formatErrorMessage(e);
                          });
                        }
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save'),
            ),
          ],
        ),
      ),
    );
    qCtrl.dispose();
    aCtrl.dispose();
  }

  Future<void> _confirmDeleteFaq(HotelFaqItem faq) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete FAQ?'),
        content: Text('Delete "${faq.question}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _ds.deleteVendorFaq(faq.id);
      await _loadAll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(formatErrorMessage(e))),
        );
      }
    }
  }

  Widget _buildFaqsFeedbackTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Add Hotel FAQ'),
                const SizedBox(height: AppSpacing.sm),
                AppTextField(controller: _faqQCtrl, label: 'Question'),
                const SizedBox(height: AppSpacing.sm),
                AppTextField(controller: _faqACtrl, label: 'Answer', maxLines: 2),
                const SizedBox(height: AppSpacing.sm),
                AppButton(
                  label: 'Add FAQ',
                  fullWidth: false,
                  onPressed: () async {
                    await _ds.createVendorFaq({
                      'question': _faqQCtrl.text.trim(),
                      'answer': _faqACtrl.text.trim(),
                    });
                    _faqQCtrl.clear();
                    _faqACtrl.clear();
                    await _loadAll();
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          ..._faqs.map(
            (f) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: AppCard(
                child: ListTile(
                  title: Text(f.question),
                  subtitle: Text(f.answer),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppSvgIconButton(
                        assetPath: AppSvgAssets.edit,
                        size: 28,
                        tooltip: 'Edit FAQ',
                        onPressed: () => _showEditFaqDialog(f),
                      ),
                      const SizedBox(width: 4),
                      AppSvgIconButton(
                        assetPath: AppSvgAssets.delete,
                        size: 28,
                        tooltip: 'Delete FAQ',
                        onPressed: () => _confirmDeleteFaq(f),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          const Text('Customer Feedback'),
          const SizedBox(height: AppSpacing.xs),
          ..._feedbackList.map(
            (fb) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: AppCard(
                child: ListTile(
                  title: Text('${fb.category} • ${fb.rating ?? '-'}/5'),
                  subtitle: Text(fb.message),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPoliciesTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppTextField(
              controller: _termsCtrl,
              label: 'Hotel Terms & Conditions',
              maxLines: 5,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _privacyCtrl,
              label: 'Hotel Privacy Policy',
              maxLines: 5,
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: 'Save Hotel Policies',
              fullWidth: false,
              onPressed: () async {
                try {
                  final saved = await _ds.updateVendorPolicies({
                    'termsAndConditions': _termsCtrl.text.trim(),
                    'privacyPolicy': _privacyCtrl.text.trim(),
                  });
                  if (mounted) {
                    _termsCtrl.text = saved.termsAndConditions ?? '';
                    _privacyCtrl.text = saved.privacyPolicy ?? '';
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Policies updated')),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(formatErrorMessage(e))),
                    );
                  }
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
