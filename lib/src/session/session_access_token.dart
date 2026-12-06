/// @docImport '../capabilities/api_client.dart';
/// @docImport '../capabilities/session_context.dart';
/// @docImport 'session_owner.dart';
library;

import 'package:flutter/foundation.dart';

/// Value that holds the access token Core sends on every backend call.
///
/// Use this in the micro app that owns the login flow, to answer
/// [SessionOwner.accessToken] and [SessionOwner.refresh].
///
/// This is **not** the refresh token, which never leaves the session owner,
/// and it is **not** for other micro apps: neither [SessionState] nor
/// [ApiClient] exposes it.
///
/// Built-in: Core reads it for each backend call and sends [token] as
/// `Authorization: <authorizationScheme> <token>`. When [expiresAt] is less
/// than 30 seconds away, Core asks the owner to refresh before the call.
///
/// Rules:
/// * Compute [expiresAt] on the device when the token arrives: the time of
///   receipt plus the token's lifetime, such as the `expires_in` field of an
///   OAuth response. Never read it from the JWT's `exp` claim, which uses the
///   server's clock. Leave it `null` when the backend gives no lifetime.
/// * [toString] masks the token, so printing this value never leaks it.
///   Never log, report, or show the token yourself.
///
/// Usage from a session owner:
/// ```dart
/// final receivedAt = DateTime.now();
/// final accessToken = SessionAccessToken(
///   token: body['access_token'] as String,
///   expiresAt: receivedAt.add(Duration(seconds: body['expires_in'] as int)),
/// );
/// ```
@immutable
final class SessionAccessToken {
  /// Creates an access token.
  ///
  /// Parameters:
  /// * [token] - The token sent on every backend call; not empty.
  /// * [expiresAt] - Optional device-clock instant at which [token] expires;
  ///   defaults to `null`, which means unknown.
  /// * [authorizationScheme] - The scheme written before [token] in the
  ///   `Authorization` header; defaults to `Bearer`.
  const SessionAccessToken({
    required this.token,
    this.expiresAt,
    this.authorizationScheme = 'Bearer',
  });

  /// Token that Core sends on every backend call.
  ///
  /// It is never printed, logged, or reported.
  final String token;

  /// Optional device-clock instant at which [token] expires.
  ///
  /// When it is known, Core asks for a refresh before a call once it is less
  /// than 30 seconds away. When it is `null`, Core asks only after the
  /// backend answers HTTP 401.
  final DateTime? expiresAt;

  /// Scheme written before [token] in the `Authorization` header, such as
  /// `Bearer` or `DPoP`.
  final String authorizationScheme;

  @override
  bool operator ==(Object other) =>
      other is SessionAccessToken &&
      other.token == token &&
      other.expiresAt == expiresAt &&
      other.authorizationScheme == authorizationScheme;

  @override
  int get hashCode => Object.hash(token, expiresAt, authorizationScheme);

  /// Returns a description with the scheme and the expiry, and the token
  /// masked as `***`, so printing it never leaks the token.
  @override
  String toString() =>
      'SessionAccessToken(token: ***, expiresAt: $expiresAt, '
      'authorizationScheme: $authorizationScheme)';
}
