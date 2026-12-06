/// @docImport '../capabilities/api_client.dart';
/// @docImport '../capabilities/crash_reporter.dart';
/// @docImport '../capabilities/session_context.dart';
/// @docImport 'app_session_broadcast.dart';
/// @docImport 'app_session_end_reason.dart';
/// @docImport 'app_session_event.dart';
/// @docImport 'app_session_owner.dart';
library;

import 'package:flutter/foundation.dart';

import '../capabilities/session_context.dart';

/// Value that holds the user's session: who signed in, and the tokens that
/// only Core and the session owner ever see.
///
/// Use this in the micro app that owns the login flow, to announce a new
/// session in an [AppSessionStarted] and to return refreshed tokens from
/// [AppSessionOwner.refresh].
///
/// This is **not** for other micro apps: they never receive tokens. They
/// read [SessionState] through [SessionContext], which holds only the
/// [identity]. Neither [SessionState] nor [ApiClient] exposes a token.
///
/// Built-in: Core keeps the session in memory and in secure storage, sends
/// [accessToken] on every backend call as `Authorization: <scheme> <token>`,
/// and gives the session back to the owner only through
/// [AppSessionOwner.attach] and [AppSessionOwner.refresh].
///
/// Rules:
/// * Compute each expiry on the device when the token arrives: the time of
///   receipt plus the token's lifetime, such as the `expires_in` field of an
///   OAuth response. Never read it from the JWT's `exp` claim, which uses the
///   server's clock.
/// * Leave an expiry `null` when the backend doesn't give a lifetime. Core
///   then never checks it.
/// * Give each user an opaque, stable [UserIdentity.userId], never an email
///   address or a phone number: Core uses it as the crash reporter's
///   pseudonymous identifier through [CrashReporter.setUserIdentifier].
/// * [toString] masks both tokens and shows only the user's id, so printing
///   this value never leaks them. Never log, report, or show the tokens
///   yourself.
///
/// Usage from a session owner:
/// ```dart
/// final receivedAt = DateTime.now();
/// final session = AppSession(
///   identity: UserIdentity(userId: body['user_id'] as String),
///   accessToken: body['access_token'] as String,
///   refreshToken: body['refresh_token'] as String,
///   accessTokenExpiresAt: receivedAt.add(
///     Duration(seconds: body['expires_in'] as int),
///   ),
/// );
/// ```
@immutable
final class AppSession {
  /// Creates a session.
  ///
  /// Parameters:
  /// * [identity] - The user who signed in.
  /// * [accessToken] - The token sent on every backend call; not empty.
  /// * [refreshToken] - The token the owner exchanges for a new access
  ///   token; not empty.
  /// * [accessTokenExpiresAt] - Optional device-clock instant at which
  ///   [accessToken] expires; defaults to `null`, which means unknown.
  /// * [refreshTokenExpiresAt] - Optional device-clock instant at which
  ///   [refreshToken] expires; defaults to `null`, which means unknown.
  /// * [authorizationScheme] - The scheme written before [accessToken] in
  ///   the `Authorization` header; defaults to `Bearer`.
  const AppSession({
    required this.identity,
    required this.accessToken,
    required this.refreshToken,
    this.accessTokenExpiresAt,
    this.refreshTokenExpiresAt,
    this.authorizationScheme = 'Bearer',
  });

  /// User who signed in, which Core publishes to every micro app as
  /// [Authenticated].
  final UserIdentity identity;

  /// Token that Core sends on every backend call.
  ///
  /// It is never printed, logged, or reported.
  final String accessToken;

  /// Token that the owner exchanges for a new [accessToken].
  ///
  /// Core gives it back to the owner only through [AppSessionOwner.attach]
  /// and [AppSessionOwner.refresh].
  final String refreshToken;

  /// Optional device-clock instant at which [accessToken] expires.
  ///
  /// When it is known, Core refreshes the session before a call once it is
  /// less than 30 seconds away. When it is `null`, Core refreshes only after
  /// the backend answers HTTP 401.
  final DateTime? accessTokenExpiresAt;

  /// Optional device-clock instant at which [refreshToken] expires.
  ///
  /// When it is known and has passed, Core ends the session with
  /// [AppSessionEndReason.refreshTokenExpired], without asking for a
  /// refresh. When it is `null`, Core never checks it.
  final DateTime? refreshTokenExpiresAt;

  /// Scheme written before [accessToken] in the `Authorization` header, such
  /// as `Bearer` or `DPoP`.
  final String authorizationScheme;

  /// Returns a copy with the given values replaced.
  ///
  /// Parameters:
  /// * [identity] - Optional new user; defaults to this session's.
  /// * [accessToken] - Optional new access token; defaults to this
  ///   session's.
  /// * [refreshToken] - Optional new refresh token; defaults to this
  ///   session's, for a backend that doesn't rotate it.
  /// * [accessTokenExpiresAt] - Optional new access token expiry; defaults
  ///   to this session's.
  /// * [refreshTokenExpiresAt] - Optional new refresh token expiry; defaults
  ///   to this session's.
  /// * [authorizationScheme] - Optional new scheme; defaults to this
  ///   session's.
  ///
  /// Returns the new session. An expiry can't be cleared to `null` this way;
  /// create a new [AppSession] instead.
  AppSession copyWith({
    UserIdentity? identity,
    String? accessToken,
    String? refreshToken,
    DateTime? accessTokenExpiresAt,
    DateTime? refreshTokenExpiresAt,
    String? authorizationScheme,
  }) => AppSession(
    identity: identity ?? this.identity,
    accessToken: accessToken ?? this.accessToken,
    refreshToken: refreshToken ?? this.refreshToken,
    accessTokenExpiresAt: accessTokenExpiresAt ?? this.accessTokenExpiresAt,
    refreshTokenExpiresAt: refreshTokenExpiresAt ?? this.refreshTokenExpiresAt,
    authorizationScheme: authorizationScheme ?? this.authorizationScheme,
  );

  @override
  bool operator ==(Object other) =>
      other is AppSession &&
      other.identity == identity &&
      other.accessToken == accessToken &&
      other.refreshToken == refreshToken &&
      other.accessTokenExpiresAt == accessTokenExpiresAt &&
      other.refreshTokenExpiresAt == refreshTokenExpiresAt &&
      other.authorizationScheme == authorizationScheme;

  @override
  int get hashCode => Object.hash(
    identity,
    accessToken,
    refreshToken,
    accessTokenExpiresAt,
    refreshTokenExpiresAt,
    authorizationScheme,
  );

  /// Returns a description with the user's id, the scheme, and the expiries,
  /// and both tokens masked as `***`, so printing a session never leaks
  /// them.
  @override
  String toString() =>
      'AppSession(userId: ${identity.userId}, accessToken: ***, '
      'refreshToken: ***, accessTokenExpiresAt: $accessTokenExpiresAt, '
      'refreshTokenExpiresAt: $refreshTokenExpiresAt, '
      'authorizationScheme: $authorizationScheme)';
}
