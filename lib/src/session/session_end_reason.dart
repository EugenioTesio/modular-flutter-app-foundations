/// @docImport '../exceptions/session_refresh_exception.dart';
/// @docImport 'session_keeper.dart';
/// @docImport 'session_source.dart';
/// @docImport 'session_tokens.dart';
library;

/// Reason that Core gives when it ends the session itself.
///
/// Use this in [SessionSource.onSessionEnded] to clean up what the session
/// source keeps, or to tell the user why they must sign in again.
///
/// This is **not** reported for a sign-out that the session source asked for
/// through [SessionKeeper.signOut].
///
/// Built-in: Core ends the session, notifies every micro app, and then calls
/// [SessionSource.onSessionEnded] with one of these values.
///
/// Usage from a session source:
/// ```dart
/// @override
/// void onSessionEnded(SessionEndReason reason) {
///   final message = switch (reason) {
///     SessionEndReason.refreshRejected => 'Your session was closed.',
///     SessionEndReason.refreshTokenExpired => 'Your session expired.',
///   };
///   _pendingSignInMessage = message;
/// }
/// ```
enum SessionEndReason {
  /// Refresh that the session source answered with a
  /// [SessionRefreshRejectedException].
  refreshRejected,

  /// Expiry of the refresh token, known from
  /// [SessionTokens.refreshTokenExpiresAt], that has passed.
  refreshTokenExpired,
}
