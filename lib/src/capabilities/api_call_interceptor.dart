import 'dart:collection';

import '../exceptions/api_exception.dart';
import 'api_client.dart';

/// Contract that runs around each call sent through an [ApiClient]: before
/// the call is sent, and when it fails.
///
/// Use this to set headers that depend on state, such as an access token, to
/// stop a call that can't succeed, or to recover from a failed call, for
/// example by renewing a token and sending the call again.
///
/// This is **not** an [ApiClient]: an interceptor never sends a call itself.
/// Like a Dio interceptor, it tells the client what to do next through the
/// handler each method receives.
///
/// Built-in: Core implements the handlers, and runs the interceptors the host
/// lists in its configuration on every call of every micro app. A micro app
/// that offers an interceptor, such as the auth micro app, implements this
/// contract and gives the host the instance to list.
///
/// Rules:
/// * [onRequest] runs before the call is sent, in list order. Each
///   interceptor sees the headers earlier ones set, and a header it sets
///   replaces one of the same name.
/// * [onError] runs, in list order, when a call that was sent fails: with a
///   status error, `noConnectivity`, `timeout`, `invalidResponse`, or
///   `unknown`. It doesn't run for an `invalidRequest`, or for a call an
///   interceptor rejected in [onRequest].
/// * Each method calls exactly one method of its handler before its future
///   completes. A method that throws, or that completes without calling its
///   handler, stops the call with [ApiExceptionType.unknown]. A second call
///   to a handler is ignored.
/// * A call is sent again at most once. On a call whose [ApiCall.isRetry] is
///   `true`, [ApiCallErrorHandler.retry] passes the exception on instead.
/// * Headers an interceptor sets never reach logs, analytics, crash reports,
///   or traces, and an interceptor never logs a token or personal data
///   itself.
///
/// Usage from a host:
/// ```dart
/// final class DeviceIdInterceptor implements ApiCallInterceptor {
///   const DeviceIdInterceptor(this.deviceId);
///
///   final String deviceId;
///
///   @override
///   Future<void> onRequest(ApiCall call, ApiCallRequestHandler handler) async {
///     call.headers['X-Device-Id'] = deviceId;
///     handler.next(call);
///   }
///
///   @override
///   Future<void> onError(
///     ApiCall call,
///     ApiException exception,
///     ApiCallErrorHandler handler,
///   ) async {
///     handler.next(exception);
///   }
/// }
/// ```
abstract interface class ApiCallInterceptor {
  /// Decides what happens to a call before it is sent.
  ///
  /// Parameters:
  /// * [call] - The method, the resolved address, the caller, and the
  ///   headers set so far, which the interceptor can add to or replace.
  /// * [handler] - Where the interceptor gives its decision:
  ///   [ApiCallRequestHandler.next] to go on, [ApiCallRequestHandler.resolve]
  ///   to answer without sending, or [ApiCallRequestHandler.reject] to stop
  ///   the call.
  ///
  /// Returns once the decision is given. Throwing, or returning without a
  /// decision, stops the call with [ApiExceptionType.unknown].
  Future<void> onRequest(ApiCall call, ApiCallRequestHandler handler);

  /// Decides what happens to a call that was sent and failed.
  ///
  /// Parameters:
  /// * [call] - The call as it was sent, with the headers every interceptor
  ///   set.
  /// * [exception] - Why the call failed, as the previous interceptor passed
  ///   it on.
  /// * [handler] - Where the interceptor gives its decision:
  ///   [ApiCallErrorHandler.next] to pass the exception on,
  ///   [ApiCallErrorHandler.resolve] to answer with a response,
  ///   [ApiCallErrorHandler.reject] to stop with an exception, or
  ///   [ApiCallErrorHandler.retry] to send the call again.
  ///
  /// Returns once the decision is given. Throwing, or returning without a
  /// decision, stops the call with [ApiExceptionType.unknown].
  Future<void> onError(
    ApiCall call,
    ApiException exception,
    ApiCallErrorHandler handler,
  );
}

/// Contract through which an [ApiCallInterceptor] decides what happens to a
/// call before it is sent.
///
/// Use this inside [ApiCallInterceptor.onRequest], and call exactly one of
/// its methods.
///
/// This is **not** something a micro app implements: the client does, once
/// per call and interceptor. A test may implement it with a fake that records
/// the decision.
///
/// Built-in: Core implements it. After [next], the next interceptor runs, and
/// after the last one the call is sent.
///
/// Usage from a host:
/// ```dart
/// if (call.uri.path.startsWith('/legacy/')) {
///   handler.reject(const ApiException(type: ApiExceptionType.clientError));
/// } else {
///   handler.next(call);
/// }
/// ```
abstract interface class ApiCallRequestHandler {
  /// Lets the call go on: the next interceptor runs, then the call is sent.
  ///
  /// Parameters:
  /// * [call] - The call to go on with, usually the one the interceptor
  ///   received.
  void next(ApiCall call);

  /// Answers the call with a response, without sending it. Later
  /// interceptors don't run, and neither does [ApiCallInterceptor.onError].
  ///
  /// Parameters:
  /// * [response] - The response the caller gets.
  void resolve(ApiResponse response);

  /// Stops the call. Later interceptors don't run, nothing is sent, and
  /// [ApiCallInterceptor.onError] doesn't run.
  ///
  /// Parameters:
  /// * [exception] - The exception the caller gets.
  void reject(ApiException exception);
}

/// Contract through which an [ApiCallInterceptor] decides what happens to a
/// call that was sent and failed.
///
/// Use this inside [ApiCallInterceptor.onError], and call exactly one of its
/// methods.
///
/// This is **not** something a micro app implements: the client does, once
/// per failed call and interceptor. A test may implement it with a fake that
/// records the decision.
///
/// Built-in: Core implements it. After [next], the next interceptor sees the
/// exception, and after the last one the caller gets it.
///
/// Usage from a host:
/// ```dart
/// if (exception.type == ApiExceptionType.timeout && !call.isRetry) {
///   handler.retry();
/// } else {
///   handler.next(exception);
/// }
/// ```
abstract interface class ApiCallErrorHandler {
  /// Passes the exception on: the next interceptor sees it, and after the
  /// last one the caller gets it.
  ///
  /// Parameters:
  /// * [exception] - The exception to pass on, usually the one the
  ///   interceptor received.
  void next(ApiException exception);

  /// Answers the caller with a response instead of the exception. Later
  /// interceptors don't run.
  ///
  /// Parameters:
  /// * [response] - The response the caller gets.
  void resolve(ApiResponse response);

  /// Stops the call with an exception. Later interceptors don't run.
  ///
  /// Parameters:
  /// * [exception] - The exception the caller gets.
  void reject(ApiException exception);

  /// Sends the call again. Later interceptors don't see this failure. The
  /// call goes out as a new [ApiCall] whose [ApiCall.isRetry] is `true`:
  /// every interceptor's [ApiCallInterceptor.onRequest] runs again, and a
  /// failure of the retry goes through [ApiCallInterceptor.onError] again.
  ///
  /// On a call that is already a retry, it passes the exception on, as
  /// [next] does.
  void retry();
}

/// Value that describes one backend call, as an [ApiCallInterceptor] sees it.
///
/// Use this inside an interceptor to read where the call goes and who sent
/// it, and to add or replace its headers.
///
/// This is **not** the [ApiRequest] a micro app sent: it carries no body, so
/// an interceptor can neither read nor change the payload.
///
/// Built-in: Core builds one for each time it sends a call, after resolving
/// the address and adding the host's API headers.
///
/// Usage from a host:
/// ```dart
/// if (call.uri.path.startsWith('/payments/')) {
///   call.headers['X-Payment-Flow'] = 'v2';
/// }
/// handler.next(call);
/// ```
final class ApiCall {
  /// Creates a call description.
  ///
  /// Parameters:
  /// * [method] - The call's HTTP method.
  /// * [uri] - The resolved address, query included.
  /// * [owner] - Optional id of the calling micro app; `null` for the host.
  /// * [isRetry] - Whether this is the second time the call is sent;
  ///   defaults to `false`.
  /// * [headers] - The headers set so far; defaults to none. They are copied
  ///   into a map whose keys compare without case.
  ApiCall({
    required this.method,
    required this.uri,
    this.owner,
    this.isRetry = false,
    Map<String, String> headers = const {},
  }) : headers = caseInsensitiveHeaders(headers);

  /// HTTP method of the call.
  final ApiMethod method;

  /// Resolved address of the call, query included.
  final Uri uri;

  /// Optional id of the calling micro app; `null` for the host.
  final String? owner;

  /// Whether this is the second time the call is sent, after an interceptor
  /// asked for a retry.
  final bool isRetry;

  /// Headers the call sends, whose names compare without case. An
  /// interceptor can add to it or replace a value.
  final Map<String, String> headers;

  /// Returns a mutable copy of [headers] whose keys compare without case,
  /// keeping the first spelling of each name.
  ///
  /// Parameters:
  /// * [headers] - The headers to copy.
  static Map<String, String> caseInsensitiveHeaders(
    Map<String, String> headers,
  ) => LinkedHashMap<String, String>(
    equals: (a, b) => a.toLowerCase() == b.toLowerCase(),
    hashCode: (key) => key.toLowerCase().hashCode,
  )..addAll(headers);

  /// Returns a description with the method, the path, the caller, and the
  /// names of the query parameters and headers, but none of their values, so
  /// printing a call never leaks a token or personal data.
  @override
  String toString() =>
      'ApiCall(${method.name} ${uri.path}, owner: ${owner ?? 'host'}, '
      '${isRetry ? 'retry, ' : ''}'
      'queryParams: ${uri.queryParameters.keys.toList()}, '
      'headers: ${headers.keys.toList()})';
}
