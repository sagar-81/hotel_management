import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/features/support/data/datasources/support_remote_datasource.dart';
import 'package:hotel_management/features/support/data/models/support_models.dart';

class LiveChatState extends Equatable {
  const LiveChatState({
    this.isLoading = false,
    this.isSending = false,
    this.errorMessage,
    this.messages = const [],
  });

  final bool isLoading;
  final bool isSending;
  final String? errorMessage;
  final List<ChatMessageItem> messages;

  LiveChatState copyWith({
    bool? isLoading,
    bool? isSending,
    String? errorMessage,
    bool clearError = false,
    List<ChatMessageItem>? messages,
  }) {
    return LiveChatState(
      isLoading: isLoading ?? this.isLoading,
      isSending: isSending ?? this.isSending,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      messages: messages ?? this.messages,
    );
  }

  @override
  List<Object?> get props => [isLoading, isSending, errorMessage, messages];
}

class LiveChatCubit extends Cubit<LiveChatState> {
  LiveChatCubit(this._dataSource) : super(const LiveChatState());

  final SupportRemoteDataSource _dataSource;

  Future<void> loadMessages({
    required String messagesEndpoint,
    String? markReadEndpoint,
  }) async {
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      final list = await _dataSource.fetchMessages(messagesEndpoint);
      if (markReadEndpoint != null) {
        await _dataSource.markRead(markReadEndpoint);
      }
      emit(state.copyWith(isLoading: false, messages: list));
    } catch (error) {
      emit(
        state.copyWith(
          isLoading: false,
          errorMessage: formatErrorMessage(error),
        ),
      );
    }
  }

  Future<void> sendText({
    required String sendEndpoint,
    required String text,
  }) async {
    await _send(sendEndpoint, {'messageType': 'TEXT', 'message': text});
  }

  Future<void> sendImage({
    required String sendEndpoint,
    required String mediaUrl,
    String? caption,
  }) async {
    await _send(sendEndpoint, {
      'messageType': 'IMAGE',
      'mediaUrl': mediaUrl,
      if (caption != null && caption.trim().isNotEmpty) 'message': caption.trim(),
    });
  }

  Future<void> sendSticker({
    required String sendEndpoint,
    required String stickerCode,
  }) async {
    await _send(sendEndpoint, {
      'messageType': 'STICKER',
      'stickerCode': stickerCode,
    });
  }

  Future<void> _send(String endpoint, Map<String, dynamic> payload) async {
    emit(state.copyWith(isSending: true, clearError: true));
    try {
      final created = await _dataSource.sendMessage(endpoint, payload);
      emit(
        state.copyWith(
          isSending: false,
          messages: [...state.messages, created],
        ),
      );
    } catch (error) {
      emit(
        state.copyWith(
          isSending: false,
          errorMessage: formatErrorMessage(error),
        ),
      );
    }
  }
}
