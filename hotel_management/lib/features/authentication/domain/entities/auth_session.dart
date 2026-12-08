import 'package:equatable/equatable.dart';
import 'package:hotel_management/features/authentication/domain/entities/auth_user.dart';

/// Authenticated session containing the user profile and tokens.
class AuthSession extends Equatable {
  const AuthSession({
    required this.user,
    required this.accessToken,
    required this.refreshToken,
  });

  final AuthUser user;
  final String accessToken;
  final String refreshToken;

  @override
  List<Object?> get props => [user, accessToken, refreshToken];
}
