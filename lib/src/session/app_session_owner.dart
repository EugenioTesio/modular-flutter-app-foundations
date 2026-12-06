/// @docImport '../capabilities/session_context.dart';
/// @docImport '../micro_app/micro_app.dart';
/// @docImport '../micro_app/micro_app_context.dart';
/// @docImport '../routing/micro_app_route.dart';
/// @docImport 'app_session_broadcast.dart';
library;

import '../capabilities/api_client.dart';
import '../common/result.dart';
import '../exceptions/api_exception.dart';
import '../exceptions/app_session_refresh_exception.dart';
import 'app_session.dart';
import 'app_session_end_reason.dart';
import 'app_session_event.dart';

/// Function that returns a fresh client for exactly one sign-in, refresh, or
/// sign-out call.
///
/// Use this in the micro app that owns the login flow: call it once per
/// token call, through the function Core passes to [AppSessionOwner.attach].
///
/// This is **not** the micro app context's [MicroAppContext.apiClient]: that
/// client attaches the session's token and refreshes on HTTP 401, which a
/// token call must never do.
///
/// Built-in: Core implements it. The client adds the host's headers for
/// every call, but never a token. It never checks an expiry, refreshes, or
/// retries. It classifies failures like any [ApiClient] and never throws. A
/// second call on the same client returns an [Err] of type
/// [ApiExceptionType.invalidRequest] without reaching the network.
///
/// Parameters:
/// * `baseUrl` - Optional address that the call's path is resolved against,
///   such as an identity provider's; defaults to the environment's base
///   address.
///
/// Usage from a session owner:
/// ```dart
/// final client = freshClient(baseUrl: identityProvider);
/// final result = await client.post('/oauth/token', body: credentials);
/// ```
typedef FreshApiClientFactory = ApiClient Function({Uri? baseUrl});

/// Contract of the one micro app that owns the login flow: it signs the user
/// in and out, and refreshes the session when Core asks.
///
/// Use this in the auth micro app, such as `auth_microapp`, whose class
/// implements both [MicroApp] and this contract. It creates its
/// [sessionEvents] stream in its constructor and announces every sign-in and
/// sign-out there. No other micro app can sign in or sign out.
///
/// This is **not** part of [MicroAppContext], and other micro apps never
/// receive it: they read the session through [SessionContext], which never
/// holds a token.
///
/// Built-in: the App Shell constructs the owner and pipes [sessionEvents]
/// into its [AppSessionBroadcast], which Core reads. Core attaches a fresh
/// client factory at startup, asks for a refresh when the access token
/// expires, and reports when it ends the session itself. Tokens flow only
/// from the session owner, through the App Shell's session broadcast, to
/// Core, and from Core to the backend.
///
/// Rules:
/// * Emit [AppSessionStarted] after each sign-in, even when a session is
///   already held, and [AppSessionEnded] with
///   [AppSessionEndReason.signedOut] after each sign-out. Never emit
///   [AppSessionRefreshed]: Core broadcasts it after [refresh].
/// * Create [sessionEvents] as a broadcast stream in the constructor, so the
///   App Shell can listen before Core starts.
/// * Send every token call through its own client from the factory given to
///   [attach], one client per call, never through
///   [MicroAppContext.apiClient].
/// * Revoke the tokens at the backend on sign-out yourself: the owner always
///   knows the current session, from [attach], its own sign-ins, and
///   [refresh].
/// * Declare the route at [signInPath] in the micro app [microAppId], with
///   [MicroAppRoute.requiresAuthentication] set to `false`.
///
/// Usage from a micro app:
/// ```dart
/// final class AuthMicroApp implements MicroApp, AppSessionOwner {
///   AuthMicroApp() : _events = StreamController.broadcast();
///
///   final StreamController<AppSessionEvent> _events;
///   late FreshApiClientFactory _freshClient;
///   AppSession? _session;
///
///   @override
///   Stream<AppSessionEvent> get sessionEvents => _events.stream;
///
///   @override
///   void attach(FreshApiClientFactory freshClient, AppSession? restored) {
///     _freshClient = freshClient;
///     _session = restored;
///   }
///
///   Future<void> signIn(Map<String, Object?> credentials) async {
///     final client = _freshClient();
///     final result = await client.post('/auth/token', body: credentials);
///     if (result case Ok(:final value)) {
///       _session = parseSession(value.body);
///       _events.add(AppSessionStarted(_session!));
///     }
///   }
///
///   // id, signInPath, refresh, onSessionEnded, routes, and the rest.
/// }
/// ```
abstract interface class AppSessionOwner {
  /// Id of the micro app that owns the session, the same as its
  /// [MicroApp.id].
  String get microAppId;

  /// Full path of the sign-in route, which the micro app [microAppId]
  /// declares and which doesn't require sign-in.
  ///
  /// Core sends signed-out users there when they open a route that requires
  /// sign-in.
  String get signInPath;

  /// Broadcast stream of every sign-in and sign-out, created in the owner's
  /// constructor.
  ///
  /// It emits [AppSessionStarted] and [AppSessionEnded] with
  /// [AppSessionEndReason.signedOut]. It does not replay past events.
  Stream<AppSessionEvent> get sessionEvents;

  /// Gives this owner the factory of fresh clients for its token calls, and
  /// the session Core restored from the device.
  ///
  /// Parameters:
  /// * [freshClient] - The factory to call once per sign-in, refresh, or
  ///   sign-out call.
  /// * [restored] - The session Core restored at startup, or `null` when the
  ///   app starts signed out.
  ///
  /// Core calls it once per startup, after restoring the stored session and
  /// before any micro app initializes.
  void attach(FreshApiClientFactory freshClient, AppSession? restored);

  /// Refreshes [session], sending the refresh call through a fresh client.
  ///
  /// Parameters:
  /// * [session] - The session Core holds, whose access token expired or is
  ///   about to.
  ///
  /// Returns an [Ok] with the refreshed session (with the same refresh token
  /// when the backend doesn't rotate it), an [Err] with an
  /// [AppSessionRefreshRejectedException] when the refresh token is no
  /// longer valid, or an [Err] with an [AppSessionRefreshFailedException]
  /// for any other failure. Should never throw: Core treats a throw as a
  /// failure of type [ApiExceptionType.unknown] and reports it.
  ///
  /// Core runs one refresh at a time, never before this owner's micro app
  /// has initialized, broadcasts [AppSessionRefreshed] with an [Ok], and
  /// discards the result when the session changed while the refresh was
  /// under way.
  Future<Result<AppSession, AppSessionRefreshException>> refresh(
    AppSession session,
  );

  /// Tells this owner that Core ended the session itself, and why.
  ///
  /// Parameters:
  /// * [reason] - Why the session ended:
  ///   [AppSessionEndReason.refreshRejected] or
  ///   [AppSessionEndReason.refreshTokenExpired].
  ///
  /// Core calls it after broadcasting the [AppSessionEnded] and after every
  /// micro app has seen the signed-out state. It isn't called for a
  /// sign-out that this owner announced.
  void onSessionEnded(AppSessionEndReason reason);
}
