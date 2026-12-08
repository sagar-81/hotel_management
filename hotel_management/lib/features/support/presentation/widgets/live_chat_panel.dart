import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/features/support/data/models/support_models.dart';
import 'package:hotel_management/features/support/presentation/bloc/live_chat_cubit.dart';

class LiveChatPanel extends StatefulWidget {
  const LiveChatPanel({
    required this.currentUserRole,
    required this.messagesEndpoint,
    required this.sendEndpoint,
    this.markReadEndpoint,
    this.title = 'Live Support Chat',
    super.key,
  });

  final String currentUserRole;
  final String messagesEndpoint;
  final String sendEndpoint;
  final String? markReadEndpoint;
  final String title;

  @override
  State<LiveChatPanel> createState() => _LiveChatPanelState();
}

class _LiveChatPanelState extends State<LiveChatPanel> {
  final _textController = TextEditingController();

  static const Map<String, String> _stickers = {
    'thumbs_up': '👍',
    'chef_kiss': '👨‍🍳',
    'plate': '🍽️',
    'heart': '❤️',
    'namaste': '🙏',
    'party': '🎉',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant LiveChatPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.messagesEndpoint != widget.messagesEndpoint) {
      _load();
    }
  }

  void _load() {
    context.read<LiveChatCubit>().loadMessages(
      messagesEndpoint: widget.messagesEndpoint,
      markReadEndpoint: widget.markReadEndpoint,
    );
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _showImageDialog() async {
    final urlCtrl = TextEditingController();
    final captionCtrl = TextEditingController();
    final cubit = context.read<LiveChatCubit>();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Send Image'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: urlCtrl,
              decoration: const InputDecoration(labelText: 'Image URL'),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: captionCtrl,
              decoration: const InputDecoration(
                labelText: 'Caption (optional)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final url = urlCtrl.text.trim();
              if (url.isNotEmpty) {
                cubit.sendImage(
                  sendEndpoint: widget.sendEndpoint,
                  mediaUrl: url,
                  caption: captionCtrl.text,
                );
                Navigator.of(ctx).pop();
              }
            },
            child: const Text('Send'),
          ),
        ],
      ),
    );
  }

  void _showStickerPicker() {
    final cubit = context.read<LiveChatCubit>();
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          children: _stickers.entries.map((entry) {
            return InkWell(
              onTap: () {
                cubit.sendSticker(
                  sendEndpoint: widget.sendEndpoint,
                  stickerCode: entry.key,
                );
                Navigator.of(ctx).pop();
              },
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Text(entry.value, style: const TextStyle(fontSize: 32)),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  String _formatTime(String iso) {
    final parsed = DateTime.tryParse(iso)?.toLocal();
    if (parsed == null) return '';
    final hh = parsed.hour.toString().padLeft(2, '0');
    final mm = parsed.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(bottom: BorderSide(color: AppColors.border)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(widget.title, style: textTheme.titleSmall),
              IconButton(
                tooltip: 'Refresh chat',
                icon: const Icon(Icons.refresh, size: 20),
                onPressed: _load,
              ),
            ],
          ),
        ),
        Expanded(
          child: BlocBuilder<LiveChatCubit, LiveChatState>(
            builder: (context, state) {
              if (state.isLoading && state.messages.isEmpty) {
                return const AppLoadingIndicator(message: 'Loading chat...');
              }
              if (state.errorMessage != null && state.messages.isEmpty) {
                return AppEmptyState(
                  icon: Icons.chat_bubble_outline,
                  title: 'Chat unavailable',
                  message: state.errorMessage!,
                  actionLabel: 'Retry',
                  onAction: _load,
                );
              }
              if (state.messages.isEmpty) {
                return const AppEmptyState(
                  icon: Icons.forum_outlined,
                  title: 'No messages yet',
                  message: 'Send a text, image, or sticker to start chatting.',
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.all(AppSpacing.md),
                itemCount: state.messages.length,
                itemBuilder: (context, index) {
                  final msg = state.messages[index];
                  final isMine = msg.senderRole == widget.currentUserRole;
                  return _MessageBubble(
                    message: msg,
                    isMine: isMine,
                    stickerEmoji: _stickers[msg.stickerCode],
                    timeLabel: _formatTime(msg.readAt ?? msg.createdAt),
                  );
                },
              );
            },
          ),
        ),
        Container(
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Send sticker',
                icon: const Icon(Icons.emoji_emotions_outlined),
                onPressed: _showStickerPicker,
              ),
              IconButton(
                tooltip: 'Send image',
                icon: const Icon(Icons.image_outlined),
                onPressed: _showImageDialog,
              ),
              Expanded(
                child: TextField(
                  controller: _textController,
                  decoration: const InputDecoration(
                    hintText: 'Type a message...',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  onSubmitted: (_) => _handleSendText(),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              IconButton.filled(
                onPressed: _handleSendText,
                icon: const Icon(Icons.send),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _handleSendText() {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    _textController.clear();
    context.read<LiveChatCubit>().sendText(
      sendEndpoint: widget.sendEndpoint,
      text: text,
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.isMine,
    required this.timeLabel,
    this.stickerEmoji,
  });

  final ChatMessageItem message;
  final bool isMine;
  final String timeLabel;
  final String? stickerEmoji;

  @override
  Widget build(BuildContext context) {
    final bgColor = isMine ? AppColors.primary : AppColors.surfaceVariant;
    final fgColor = isMine ? Colors.white : AppColors.textPrimary;

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.xs),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        constraints: const BoxConstraints(maxWidth: 320),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (message.messageType == 'STICKER')
              Text(
                stickerEmoji ?? message.stickerCode ?? '👍',
                style: const TextStyle(fontSize: 36),
              )
            else if (message.messageType == 'IMAGE' && message.mediaUrl != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      message.mediaUrl!,
                      height: 150,
                      width: 240,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Text(
                        '[Image: ${message.mediaUrl}]',
                        style: TextStyle(color: fgColor),
                      ),
                    ),
                  ),
                  if (message.message != null) ...[
                    const SizedBox(height: 4),
                    Text(message.message!, style: TextStyle(color: fgColor)),
                  ],
                ],
              )
            else
              Text(message.message ?? '', style: TextStyle(color: fgColor)),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  timeLabel,
                  style: TextStyle(
                    fontSize: 10,
                    color: isMine ? Colors.white70 : AppColors.textSecondary,
                  ),
                ),
                if (isMine) ...[
                  const SizedBox(width: 4),
                  _TickIcon(status: message.deliveryStatus),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TickIcon extends StatelessWidget {
  const _TickIcon({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    return switch (status) {
      'READ' => const Icon(Icons.done_all, size: 14, color: Colors.lightBlueAccent),
      'DELIVERED' => const Icon(Icons.done_all, size: 14, color: Colors.white70),
      _ => const Icon(Icons.done, size: 14, color: Colors.white70),
    };
  }
}
