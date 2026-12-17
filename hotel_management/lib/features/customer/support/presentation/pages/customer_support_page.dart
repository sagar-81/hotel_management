import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';
import 'package:hotel_management/features/support/data/datasources/support_remote_datasource.dart';
import 'package:hotel_management/features/support/data/models/support_models.dart';
import 'package:hotel_management/features/support/presentation/bloc/live_chat_cubit.dart';
import 'package:hotel_management/features/support/presentation/widgets/live_chat_panel.dart';

class CustomerSupportPage extends StatefulWidget {
  const CustomerSupportPage({
    this.hotelSlug = 'grand-horizon-hotel',
    super.key,
  });

  final String hotelSlug;

  @override
  State<CustomerSupportPage> createState() => _CustomerSupportPageState();
}

class _CustomerSupportPageState extends State<CustomerSupportPage> {
  SupportRemoteDataSource get _ds => sl<SupportRemoteDataSource>();

  HotelContactInfo? _contact;
  HotelPoliciesInfo? _policies;
  List<HotelFaqItem> _faqs = const [];
  ChatTicketItem? _activeTicket;

  final _subjectCtrl = TextEditingController();
  final _firstMsgCtrl = TextEditingController();
  final _feedbackCtrl = TextEditingController();
  String _feedbackCategory = 'FOOD';
  int _feedbackRating = 5;

  @override
  void initState() {
    super.initState();
    _loadHotelInfo();
  }

  Future<void> _loadHotelInfo() async {
    try {
      final contact = await _ds.fetchPublicHotelContact(widget.hotelSlug);
      final policies = await _ds.fetchPublicPolicies(widget.hotelSlug);
      final faqs = await _ds.fetchPublicFaqs(widget.hotelSlug);
      if (mounted) {
        setState(() {
          _contact = contact;
          _policies = policies;
          _faqs = faqs;
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _firstMsgCtrl.dispose();
    _feedbackCtrl.dispose();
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
              Tab(text: 'Live Chat'),
              Tab(text: 'FAQs'),
              Tab(text: 'Feedback'),
              Tab(text: 'Contact & Policies'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _buildLiveChatTab(),
                _buildFaqsTab(),
                _buildFeedbackTab(),
                _buildPoliciesContactTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveChatTab() {
    if (_activeTicket == null) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Start Live Support Chat with Hotel'),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(controller: _subjectCtrl, label: 'Subject'),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                controller: _firstMsgCtrl,
                label: 'How can the hotel help you?',
                maxLines: 3,
              ),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: 'Start Live Chat',
                fullWidth: false,
                onPressed: () async {
                  final ticket = await _ds.createCustomerTicket({
                    'hotelSlug': widget.hotelSlug,
                    'subject': _subjectCtrl.text.trim(),
                    'message': _firstMsgCtrl.text.trim(),
                  });
                  if (mounted) {
                    setState(() => _activeTicket = ticket);
                  }
                },
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: AppCard(
        padding: EdgeInsets.zero,
        child: BlocProvider<LiveChatCubit>(
          create: (_) => sl<LiveChatCubit>(),
          child: LiveChatPanel(
            currentUserRole: 'CUSTOMER',
            title: _activeTicket!.subject,
            messagesEndpoint:
                '${ApiEndpoints.customerSupportTickets}/${_activeTicket!.id}/messages',
            sendEndpoint:
                '${ApiEndpoints.customerSupportTickets}/${_activeTicket!.id}/messages',
            markReadEndpoint:
                '${ApiEndpoints.customerSupportTickets}/${_activeTicket!.id}/read',
          ),
        ),
      ),
    );
  }

  Widget _buildFaqsTab() {
    if (_faqs.isEmpty) {
      return const Center(child: Text('No FAQs published by this hotel yet.'));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: _faqs.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
      itemBuilder: (ctx, i) => AppCard(
        child: ExpansionTile(
          title: Text(_faqs[i].question),
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Text(_faqs[i].answer),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeedbackTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _feedbackCategory,
              decoration: const InputDecoration(
                labelText: 'Category',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'FOOD', child: Text('Food')),
                DropdownMenuItem(value: 'SERVICE', child: Text('Service')),
                DropdownMenuItem(value: 'AMBIENCE', child: Text('Ambience')),
                DropdownMenuItem(value: 'APP', child: Text('App')),
                DropdownMenuItem(value: 'OTHER', child: Text('Other')),
              ],
              onChanged: (v) => setState(() => _feedbackCategory = v ?? 'FOOD'),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                const Text('Rating: '),
                ...List.generate(5, (i) {
                  final star = i + 1;
                  return IconButton(
                    icon: Icon(
                      star <= _feedbackRating ? Icons.star : Icons.star_border,
                      color: Colors.amber,
                    ),
                    onPressed: () => setState(() => _feedbackRating = star),
                  );
                }),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              controller: _feedbackCtrl,
              label: 'Your Feedback',
              maxLines: 3,
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: 'Submit Feedback',
              fullWidth: false,
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                final message = _feedbackCtrl.text.trim();
                if (message.isEmpty) {
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text('Please enter your feedback first.'),
                    ),
                  );
                  return;
                }
                try {
                  await _ds.submitCustomerFeedback({
                    'hotelSlug': widget.hotelSlug,
                    'category': _feedbackCategory,
                    'rating': _feedbackRating,
                    'message': message,
                  });
                  _feedbackCtrl.clear();
                  if (!mounted) return;
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text('Thank you for your feedback!'),
                    ),
                  );
                } catch (e) {
                  if (!mounted) return;
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        'Unable to submit feedback: ${formatErrorMessage(e)}',
                      ),
                    ),
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPoliciesContactTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        children: [
          AppCard(
            child: ListTile(
              leading: const Icon(Icons.contact_phone_outlined),
              title: Text(_contact?.hotelName ?? 'Hotel Contact'),
              subtitle: Text(
                'Email: ${_contact?.contactEmail ?? 'N/A'}\nPhone: ${_contact?.contactPhone ?? 'N/A'}\n${_contact?.address ?? ''}',
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: ListTile(
              title: const Text('Terms & Conditions'),
              subtitle: Text(
                _policies?.termsAndConditions ?? 'Standard hotel dining terms apply.',
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: ListTile(
              title: const Text('Privacy Policy'),
              subtitle: Text(
                _policies?.privacyPolicy ?? 'Standard guest privacy policy applies.',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
