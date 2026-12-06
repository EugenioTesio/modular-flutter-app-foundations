/// @docImport '../common/result.dart';
/// @docImport '../session/session_owner.dart';
library;

import 'package:flutter/foundation.dart';

import 'api_exception.dart';

/// Exception returned when the session owner can't refresh the access token.
///
/// Use this as the failure type of [SessionOwner.refresh]. It is
/// `sealed`, so a `switch` over it is checked for exhaustiveness: the refresh
/// token was rejected ([SessionRefreshRejectedException]), or the refresh
/// failed for another reason ([SessionRefreshFailedException]).
///
/// This is **not** thrown: [SessionOwner.refresh] returns it inside an
/// [Err]. Its variants live in this file because Dart requires a sealed
/// class's subtypes in the same library.
///
/// Built-in: Core decides from the variant whether the session ends or
/// stays.
@immutable
sealed class SessionRefreshException implements Exception {
  const SessionRefreshException();
}

/// Exception returned when the refresh token is no longer valid, so the
/// session ends.
///
/// Use this when the backend refuses the refresh token, for example with
/// HTTP 400 `invalid_grant` or HTTP 401.
///
/// Built-in: the owner ends the session before returning it, publishing the
/// signed-out state once. Calls waiting for the refresh return
/// [ApiExceptionType.unauthorized].
///
/// Usage from a session owner:
/// ```dart
/// return switch (await client.post('/token', body: body)) {
///   Ok(:final value) => Ok(parseAccessToken(value.body)),
///   Err(failure: ApiException(type: ApiExceptionType.unauthorized)) =>
///     const Err(SessionRefreshRejectedException()),
///   Err(:final failure) => Err(SessionRefreshFailedException(failure)),
/// };
/// ```
final class SessionRefreshRejectedException extends SessionRefreshException {
  /// Creates a rejected-refresh exception.
  const SessionRefreshRejectedException();

  @override
  bool operator ==(Object other) => other is SessionRefreshRejectedException;

  @override
  int get hashCode => (SessionRefreshRejectedException).hashCode;

  @override
  String toString() => 'SessionRefreshRejectedException()';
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
///   return Err(SessionRefreshFailedException(failure));
/// ```
final class SessionRefreshFailedException extends SessionRefreshException {
  /// Creates a failed-refresh exception.
  ///
  /// Parameters:
  /// * [cause] - The failure that the waiting calls return, such as one of
  ///   type [ApiExceptionType.noConnectivity].
  const SessionRefreshFailedException(this.cause);

  /// Failure of the refresh call, which the calls waiting for the refresh
  /// return.
  final ApiException cause;

  @override
  bool operator ==(Object other) =>
      other is SessionRefreshFailedException && other.cause == cause;

  @override
  int get hashCode => Object.hash(SessionRefreshFailedException, cause);

  @override
  String toString() => 'SessionRefreshFailedException($cause)';
}
