/// @docImport '../capabilities/api_client.dart';
/// @docImport '../capabilities/session_context.dart';
/// @docImport '../common/result.dart';
/// @docImport '../exceptions/api_exception.dart';
/// @docImport '../micro_app/micro_app_context.dart';
/// @docImport 'session_source.dart';
library;

import '../capabilities/api_client.dart';
import 'session_grant.dart';
import 'session_tokens.dart';

/// Contract that keeps the session on behalf of a [SessionSource].
///
/// Use this in the micro app that owns the login flow, through the keeper
/// that Core passes to [SessionSource.attach]: grant a session after sign-in,
/// end it on sign-out, and get a fresh client for every token call.
///
/// This is **not** available to other micro apps, and it is **not** part of
/// [MicroAppContext]: they read the session through [SessionContext], which
/// never holds a token.
///
/// Built-in: Core implements it. Tokens flow only from the session source to
/// Core, and from Core to the backend.
///
/// Rules:
/// * Send every sign-in, refresh, and sign-out call through its own
///   [freshClient], one client per call. Never send a token call through the
///   micro app context's [MicroAppContext.apiClient]: that client attaches
///   the session's token and refreshes on HTTP 401, which a token call must
///   never do.
/// * Never log, report, or show the tokens that [signOut] returns.
///
/// Usage from a session source:
/// ```dart
/// final client = keeper.freshClient(baseUrl: identityProvider);
/// final result = await client.post('/oauth/token', body: credentials);
/// if (result case Ok(:final value)) {
///   await keeper.grant(parseGrant(value.body));
/// }
/// ```
abstract interface class SessionKeeper {
  /// Grants a session, replacing any tokens held, even valid ones.
  ///
  /// Parameters:
  /// * [grant] - The identity of the user who signed in, and the tokens of
  ///   the new session.
  ///
  /// Completes once every micro app can read the signed-in state through
  /// [SessionContext.current]. Never throws: when the device can't store the
  /// session, it still works in memory, but won't survive a restart.
  Future<void> grant(SessionGrant grant);

  /// Ends the session and returns the tokens it held, so the session source
  /// can revoke them.
  ///
  /// Core removes the tokens from memory and from the device. Calls already
  /// sent complete with their outcome, and later calls carry no token.
  ///
  /// Returns the held [SessionTokens], or `null` when no session was held.
  /// Never throws.
  Future<SessionTokens?> signOut();

  /// Returns a fresh client for exactly one sign-in, refresh, or sign-out
  /// call.
  ///
  /// Parameters:
  /// * [baseUrl] - Optional address that the call's path is resolved
  ///   against, such as an identity provider's; defaults to the
  ///   environment's base address.
  ///
  /// The client adds the host's headers, but never a token. It never checks
  /// an expiry, refreshes, or retries. It classifies failures like any
  /// [ApiClient] and never throws. A second call on the same client returns
  /// an [Err] of type [ApiExceptionType.invalidRequest] without reaching the
  /// network.
  ApiClient freshClient({Uri? baseUrl});
}
