/// @docImport '../capabilities/api_client.dart';
/// @docImport '../capabilities/crash_reporter.dart';
/// @docImport '../capabilities/session_context.dart';
/// @docImport '../exceptions/api_exception.dart';
/// @docImport '../micro_app/micro_app.dart';
/// @docImport '../micro_app/micro_app_context.dart';
/// @docImport '../routing/micro_app_route.dart';
library;

import '../common/result.dart';
import '../exceptions/session_refresh_exception.dart';
import 'session_end_reason.dart';
import 'session_keeper.dart';
import 'session_tokens.dart';

/// Contract that hands the user's session to Core.
///
/// Use this in the one micro app that owns the login flow, such as
/// `auth_microapp`. The host passes it to Core's bootstrap; no other micro
/// app ever receives it.
///
/// This is **not** part of [MicroAppContext]: other micro apps read the
/// session through [SessionContext], which never holds a token.
///
/// Built-in: Core attaches its [SessionKeeper] at startup, asks for a
/// refresh when the access token expires, and reports when it ends the
/// session itself. Tokens flow only from the session source to Core, and from
/// Core to the backend.
///
/// Rules:
/// * Compute each expiry in [SessionTokens] as the time of receipt plus the
///   token's lifetime (`expires_in`), never from the JWT's `exp` claim.
/// * Send every token call through its own [SessionKeeper.freshClient], one
///   client per call, never through [MicroAppContext.apiClient].
/// * Give each user an opaque, stable [UserIdentity.userId], never an email
///   address or a phone number: Core uses it as the crash reporter's
///   pseudonymous identifier through [CrashReporter.setUserIdentifier].
/// * Declare the route at [signInPath] in the micro app [microAppId], with
///   [MicroAppRoute.requiresAuthentication] set to `false`.
///
/// Usage from a micro app:
/// ```dart
/// final class AuthSessionSource implements SessionSource {
///   SessionKeeper? _keeper;
///
///   @override
///   String get microAppId => 'auth';
///
///   @override
///   String get signInPath => '/auth/sign-in';
///
///   @override
///   void attach(SessionKeeper keeper) => _keeper = keeper;
///
///   @override
///   Future<Result<SessionTokens, SessionRefreshException>> refresh(
///     SessionTokens tokens,
///   ) async {
///     final client = _keeper!.freshClient();
///     return switch (await client.post(
///       '/auth/refresh',
///       body: {'refresh_token': tokens.refreshToken},
///     )) {
///       Ok(:final value) => Ok(parseTokens(value.body)),
///       Err(failure: ApiException(type: ApiExceptionType.unauthorized)) =>
///         const Err(SessionRefreshRejectedException()),
///       Err(:final failure) => Err(SessionRefreshFailedException(failure)),
///     };
///   }
///
///   @override
///   void onSessionEnded(SessionEndReason reason) => clearSignInForm();
/// }
/// ```
abstract interface class SessionSource {
  /// Id of the micro app that provides this source, the same as its
  /// [MicroApp.id].
  String get microAppId;

  /// Full path of the sign-in route, which the micro app [microAppId]
  /// declares and which doesn't require sign-in.
  ///
  /// Core sends signed-out users there when they open a route that requires
  /// sign-in.
  String get signInPath;

  /// Gives this source the keeper that it grants sessions through.
  ///
  /// Parameters:
  /// * [keeper] - The keeper that holds the session from now on.
  ///
  /// Core calls it once per startup, after restoring the stored session and
  /// before any micro app initializes.
  void attach(SessionKeeper keeper);

  /// Refreshes [tokens], sending the refresh call through a fresh client
  /// from the keeper.
  ///
  /// Parameters:
  /// * [tokens] - The tokens that Core holds, whose access token expired or
  ///   is about to.
  ///
  /// Returns an [Ok] with the new tokens (with the same refresh token when
  /// the backend doesn't rotate it), an [Err] with a
  /// [SessionRefreshRejectedException] when the refresh token is no longer
  /// valid, or an [Err] with a [SessionRefreshFailedException] for any other
  /// failure. Should never throw: Core treats a throw as a failure of type
  /// [ApiExceptionType.unknown] and reports it.
  ///
  /// Core runs one refresh at a time, never before this source's micro app
  /// has initialized, and discards the result when the session changed while
  /// the refresh was under way.
  Future<Result<SessionTokens, SessionRefreshException>> refresh(
    SessionTokens tokens,
  );

  /// Tells this source that Core ended the session itself, and why.
  ///
  /// Parameters:
  /// * [reason] - Why the session ended.
  ///
  /// Core calls it after every micro app has seen the signed-out state. It
  /// isn't called for a sign-out that this source asked for through
  /// [SessionKeeper.signOut].
  void onSessionEnded(SessionEndReason reason);
}
