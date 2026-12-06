/// @docImport '../exceptions/app_session_refresh_exception.dart';
/// @docImport 'app_session.dart';
/// @docImport 'app_session_event.dart';
/// @docImport 'app_session_owner.dart';
library;

/// Reason that a session ended, carried by an [AppSessionEnded].
///
/// Use this in the micro app that owns the login flow: emit
/// [AppSessionEnded] with [signedOut] when the user signs out, and read the
/// other values in [AppSessionOwner.onSessionEnded] to clean up or tell the
/// user why they must sign in again.
///
/// This is **not** for other micro apps: they see only that the session
/// state became `Unauthenticated`.
///
/// Built-in: Core ends the session itself with [refreshRejected] or
/// [refreshTokenExpired], publishes the signed-out state to every micro app,
/// and then calls [AppSessionOwner.onSessionEnded].
///
/// Usage from a session owner:
/// ```dart
/// @override
/// void onSessionEnded(AppSessionEndReason reason) {
///   _pendingSignInMessage = switch (reason) {
///     AppSessionEndReason.signedOut => null,
///     AppSessionEndReason.refreshRejected => 'Your session was closed.',
///     AppSessionEndReason.refreshTokenExpired => 'Your session expired.',
///   };
/// }
/// ```
enum AppSessionEndReason {
  /// Sign-out that the user asked for, announced by the owner.
  signedOut,

  /// Refresh that the owner answered with an
  /// [AppSessionRefreshRejectedException].
  refreshRejected,

  /// Expiry of the refresh token, known from
  /// [AppSession.refreshTokenExpiresAt], that has passed.
  refreshTokenExpired,
}
