/// @docImport '../common/result.dart';
/// @docImport '../session/session_end_reason.dart';
/// @docImport '../session/session_source.dart';
library;

import 'package:flutter/foundation.dart';

import 'api_exception.dart';

/// Exception returned when the session source can't refresh the tokens.
///
/// Use this as the failure type of [SessionSource.refresh]. It is `sealed`,
/// so a `switch` over it is checked for exhaustiveness: the refresh token was
/// rejected ([SessionRefreshRejectedException]), or the refresh failed for
/// another reason ([SessionRefreshFailedException]).
///
/// This is **not** thrown: [SessionSource.refresh] returns it inside an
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
/// Built-in: Core ends the session and notifies every micro app once. Calls
/// waiting for the refresh return [ApiExceptionType.unauthorized]. Core then
/// calls [SessionSource.onSessionEnded] with
/// [SessionEndReason.refreshRejected].
///
/// Usage from a session source:
/// ```dart
/// return switch (await client.post('/token', body: body)) {
///   Ok(:final value) => Ok(parseTokens(value.body)),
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
/// Usage from a session source:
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
