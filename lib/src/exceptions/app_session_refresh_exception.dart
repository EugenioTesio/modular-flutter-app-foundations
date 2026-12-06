/// @docImport '../common/result.dart';
/// @docImport '../session/app_session_end_reason.dart';
/// @docImport '../session/app_session_event.dart';
/// @docImport '../session/app_session_owner.dart';
library;

import 'package:flutter/foundation.dart';

import 'api_exception.dart';

/// Exception returned when the session owner can't refresh the session.
///
/// Use this as the failure type of [AppSessionOwner.refresh]. It is
/// `sealed`, so a `switch` over it is checked for exhaustiveness: the refresh
/// token was rejected ([AppSessionRefreshRejectedException]), or the refresh
/// failed for another reason ([AppSessionRefreshFailedException]).
///
/// This is **not** thrown: [AppSessionOwner.refresh] returns it inside an
/// [Err]. Its variants live in this file because Dart requires a sealed
/// class's subtypes in the same library.
///
/// Built-in: Core decides from the variant whether the session ends or
/// stays.
@immutable
sealed class AppSessionRefreshException implements Exception {
  const AppSessionRefreshException();
}

/// Exception returned when the refresh token is no longer valid, so the
/// session ends.
///
/// Use this when the backend refuses the refresh token, for example with
/// HTTP 400 `invalid_grant` or HTTP 401.
///
/// Built-in: Core ends the session, broadcasts an [AppSessionEnded] with
/// [AppSessionEndReason.refreshRejected], and notifies every micro app once.
/// Calls waiting for the refresh return [ApiExceptionType.unauthorized].
/// Core then calls [AppSessionOwner.onSessionEnded].
///
/// Usage from a session owner:
/// ```dart
/// return switch (await client.post('/token', body: body)) {
///   Ok(:final value) => Ok(parseSession(value.body)),
///   Err(failure: ApiException(type: ApiExceptionType.unauthorized)) =>
///     const Err(AppSessionRefreshRejectedException()),
///   Err(:final failure) => Err(AppSessionRefreshFailedException(failure)),
/// };
/// ```
final class AppSessionRefreshRejectedException
    extends AppSessionRefreshException {
  /// Creates a rejected-refresh exception.
  const AppSessionRefreshRejectedException();

  @override
  bool operator ==(Object other) => other is AppSessionRefreshRejectedException;

  @override
  int get hashCode => (AppSessionRefreshRejectedException).hashCode;

  @override
  String toString() => 'AppSessionRefreshRejectedException()';
}

/// Exception returned when a refresh fails for another reason, so the session
/// stays.
///
/// Use this when the refresh call couldn't reach the backend, timed out, or
/// got an answer that isn't a rejection, such as HTTP 503.
///
/// Built-in: Core keeps the user signed in. Calls waiting for the refresh
/// return the [cause]'s [ApiException.type], and the next call tries the
/// refresh again.
///
/// Usage from a session owner:
/// ```dart
/// case Err(:final failure):
///   return Err(AppSessionRefreshFailedException(failure));
/// ```
final class AppSessionRefreshFailedException
    extends AppSessionRefreshException {
  /// Creates a failed-refresh exception.
  ///
  /// Parameters:
  /// * [cause] - The failure that the waiting calls return, such as one of
  ///   type [ApiExceptionType.noConnectivity].
  const AppSessionRefreshFailedException(this.cause);

  /// Failure of the refresh call, which the calls waiting for the refresh
  /// return.
  final ApiException cause;

  @override
  bool operator ==(Object other) =>
      other is AppSessionRefreshFailedException && other.cause == cause;

  @override
  int get hashCode => Object.hash(AppSessionRefreshFailedException, cause);

  @override
  String toString() => 'AppSessionRefreshFailedException($cause)';
}
