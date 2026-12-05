/// @docImport '../capabilities/api_client.dart';
/// @docImport '../capabilities/session_context.dart';
/// @docImport 'session_end_reason.dart';
/// @docImport 'session_grant.dart';
/// @docImport 'session_keeper.dart';
/// @docImport 'session_source.dart';
library;

import 'package:flutter/foundation.dart';

/// Value that holds the session's tokens, which only Core and the session
/// source ever see.
///
/// Use this in the micro app that owns the login flow, to hand Core the
/// tokens of a new session inside a [SessionGrant], and to return refreshed
/// tokens from [SessionSource.refresh].
///
/// This is **not** for other micro apps: they never receive tokens. Neither
/// [SessionState] nor [ApiClient] exposes them.
///
/// Built-in: Core keeps the tokens in memory and in secure storage, sends
/// [accessToken] on every backend call as `Authorization: <scheme> <token>`,
/// and gives the tokens back to the session source only through
/// [SessionSource.refresh] and [SessionKeeper.signOut].
///
/// Rules:
/// * Compute each expiry on the device when the token arrives: the time of
///   receipt plus the token's lifetime, such as the `expires_in` field of an
///   OAuth response. Never read it from the JWT's `exp` claim, which uses the
///   server's clock.
/// * Leave an expiry `null` when the backend doesn't give a lifetime. Core
///   then never checks it.
/// * [toString] masks both tokens, so printing this value never leaks them.
///   Never log, report, or show the tokens yourself.
///
/// Usage from a session source:
/// ```dart
/// final receivedAt = DateTime.now();
/// final tokens = SessionTokens(
///   accessToken: body['access_token'] as String,
///   refreshToken: body['refresh_token'] as String,
///   accessTokenExpiresAt: receivedAt.add(
///     Duration(seconds: body['expires_in'] as int),
///   ),
/// );
/// ```
@immutable
final class SessionTokens {
  /// Creates the tokens of a session.
  ///
  /// Parameters:
  /// * [accessToken] - The token sent on every backend call; not empty.
  /// * [refreshToken] - The token the session source exchanges for a new
  ///   access token; not empty.
  /// * [accessTokenExpiresAt] - Optional device-clock instant at which
  ///   [accessToken] expires; defaults to `null`, which means unknown.
  /// * [refreshTokenExpiresAt] - Optional device-clock instant at which
  ///   [refreshToken] expires; defaults to `null`, which means unknown.
  /// * [authorizationScheme] - The scheme written before [accessToken] in
  ///   the `Authorization` header; defaults to `Bearer`.
  const SessionTokens({
    required this.accessToken,
    required this.refreshToken,
    this.accessTokenExpiresAt,
    this.refreshTokenExpiresAt,
    this.authorizationScheme = 'Bearer',
  });

  /// Token that Core sends on every backend call.
  ///
  /// It is never printed, logged, or reported.
  final String accessToken;

  /// Token that the session source exchanges for a new [accessToken].
  ///
  /// Core gives it back to the session source only through
  /// [SessionSource.refresh] and [SessionKeeper.signOut].
  final String refreshToken;

  /// Optional device-clock instant at which [accessToken] expires.
  ///
  /// When it is known, Core refreshes the tokens before a call once it is
  /// less than 30 seconds away. When it is `null`, Core refreshes only after
  /// the backend answers HTTP 401.
  final DateTime? accessTokenExpiresAt;

  /// Optional device-clock instant at which [refreshToken] expires.
  ///
  /// When it is known and has passed, Core ends the session with
  /// [SessionEndReason.refreshTokenExpired], without asking for a refresh.
  /// When it is `null`, Core never checks it.
  final DateTime? refreshTokenExpiresAt;

  /// Scheme written before [accessToken] in the `Authorization` header, such
  /// as `Bearer` or `DPoP`.
  final String authorizationScheme;

  @override
  bool operator ==(Object other) =>
      other is SessionTokens &&
      other.accessToken == accessToken &&
      other.refreshToken == refreshToken &&
      other.accessTokenExpiresAt == accessTokenExpiresAt &&
      other.refreshTokenExpiresAt == refreshTokenExpiresAt &&
      other.authorizationScheme == authorizationScheme;

  @override
  int get hashCode => Object.hash(
    accessToken,
    refreshToken,
    accessTokenExpiresAt,
    refreshTokenExpiresAt,
    authorizationScheme,
  );

  /// Returns a description with the scheme and the expiries, and both tokens
  /// masked as `***`, so printing tokens never leaks them.
  @override
  String toString() =>
      'SessionTokens(accessToken: ***, refreshToken: ***, '
      'accessTokenExpiresAt: $accessTokenExpiresAt, '
      'refreshTokenExpiresAt: $refreshTokenExpiresAt, '
      'authorizationScheme: $authorizationScheme)';
}
