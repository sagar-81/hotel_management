import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/network/dio_error_mapper.dart';

void main() {
  group('User-friendly error formatting', () {
    test('maps connectionTimeout to clear timeout message', () {
      final ex = DioErrorMapper.map(
        DioException(
          requestOptions: RequestOptions(path: '/test'),
          type: DioExceptionType.connectionTimeout,
        ),
      );
      expect(ex, isA<NetworkException>());
      expect(ex.message, kTimeoutMessage);
      expect(ex.toString(), kTimeoutMessage);
    });

    test('maps connection refused to server down message', () {
      final ex = DioErrorMapper.map(
        DioException(
          requestOptions: RequestOptions(path: '/test'),
          type: DioExceptionType.connectionError,
          error: 'SocketException: Connection refused',
        ),
      );
      expect(ex.message, kServerDownMessage);
    });

    test('maps failed host lookup to no internet message', () {
      final ex = DioErrorMapper.map(
        DioException(
          requestOptions: RequestOptions(path: '/test'),
          type: DioExceptionType.unknown,
          error: 'SocketException: Failed host lookup',
        ),
      );
      expect(ex, isA<NetworkException>());
      expect(ex.message, kNoInternetMessage);
    });

    test('maps 503 response to server down message', () {
      final ex = DioErrorMapper.map(
        DioException(
          requestOptions: RequestOptions(path: '/test'),
          type: DioExceptionType.badResponse,
          response: Response<dynamic>(
            requestOptions: RequestOptions(path: '/test'),
            statusCode: 503,
          ),
        ),
      );
      expect(ex, isA<ServerException>());
      expect(ex.message, kServerDownMessage);
    });

    test('formatErrorMessage strips technical exception text', () {
      expect(
        formatErrorMessage(
          const NetworkException('No internet connection.'),
        ),
        'No internet connection.',
      );
      expect(
        formatErrorMessage(TimeoutException('timed out')),
        kTimeoutMessage,
      );
      expect(
        formatErrorMessage(
          'Exception: ClientException: Failed to fetch, uri=http://localhost',
        ),
        kNoInternetMessage,
      );
      expect(
        formatErrorMessage('FormatException: Unexpected character'),
        'Something went wrong while loading data. Please try again.',
      );
    });
  });
}
