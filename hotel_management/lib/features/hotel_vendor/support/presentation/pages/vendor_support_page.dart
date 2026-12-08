import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';
import 'package:hotel_management/features/support/data/datasources/support_remote_datasource.dart';
import 'package:hotel_management/features/support/data/models/support_models.dart';
import 'package:hotel_management/features/support/presentation/bloc/live_chat_cubit.dart';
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
                await _ds.updateVendorPolicies({
                  'termsAndConditions': _termsCtrl.text.trim(),
                  'privacyPolicy': _privacyCtrl.text.trim(),
                });
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Policies updated')),
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
