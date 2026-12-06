/// @docImport '../capabilities/crash_reporter.dart';
/// @docImport '../capabilities/key_value_store.dart';
/// @docImport '../micro_app/micro_app.dart';
/// @docImport '../micro_app/micro_app_context.dart';
/// @docImport '../routing/micro_app_route.dart';
library;

import '../capabilities/api_client.dart';
import '../capabilities/session_context.dart';
import '../common/result.dart';
import '../exceptions/api_exception.dart';
import '../exceptions/session_refresh_exception.dart';
import 'session_access_token.dart';

/// Function that returns a fresh client for exactly one sign-in, refresh, or
/// sign-out call.
///
/// Use this in the micro app that owns the login flow: call it once per
/// token call, through the function Core passes to [SessionOwner.attach].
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
/// in and out, keeps the tokens, and is the [SessionContext] every micro app
/// reads.
///
/// Use this in the auth micro app, such as `auth_microapp`, whose class
/// implements both [MicroApp] and this contract. It publishes every
/// sign-in, sign-out, expiry, and user switch on [changes], gives Core the
/// current [accessToken], and refreshes it when Core asks. No other micro
/// app can sign in or sign out.
///
/// This is **not** writable by other micro apps: they receive this owner
/// only as the read-only [SessionContext] in [MicroAppContext.session], and
/// [SessionState] never holds a token.
///
/// Built-in: the host includes the owner among its micro apps and passes it
/// to Core's bootstrap. Core initializes it before every other micro app,
/// gives it to each micro app as its [SessionContext], attaches a fresh
/// client factory, sends [accessToken] on every backend call, and asks for a
/// refresh when the token expires or the backend answers HTTP 401. Tokens
/// flow only from the session owner to Core, and from Core to the backend.
///
/// Rules:
/// * Restore the stored session before your micro app's initialization
///   completes, so [current] is right from every other micro app's first
///   read.
/// * Keep the identity and both tokens in your own secure store, under your
///   declared stored keys, through [SecureKeyValueStore]. The refresh token
///   never leaves the owner.
/// * End the session yourself, publishing `Unauthenticated` on [changes],
///   when the user signs out, when a refresh is rejected, and when the
///   refresh token's known expiry has passed, checked at start and whenever
///   the app returns to the foreground. Revoke the tokens at the backend on
///   sign-out.
/// * Send every token call through its own client from the factory given to
///   [attach], one client per call, never through
///   [MicroAppContext.apiClient].
/// * Give each user an opaque, stable [UserIdentity.userId], never an email
///   address or a phone number: Core uses it as the crash reporter's
///   pseudonymous identifier through [CrashReporter.setUserIdentifier].
/// * Declare the route at [signInPath] in the micro app [microAppId], with
///   [MicroAppRoute.requiresAuthentication] set to `false`.
///
/// Usage from a micro app:
/// ```dart
/// final class AuthMicroApp implements MicroApp, SessionOwner {
///   final _changes = StreamController<SessionState>.broadcast();
///   late FreshApiClientFactory _freshClient;
///   SessionState _current = const Unauthenticated();
///   SessionAccessToken? _accessToken;
///
///   @override
///   SessionState get current => _current;
///
///   @override
///   Stream<SessionState> get changes => _changes.stream;
///
///   @override
///   SessionAccessToken? get accessToken => _accessToken;
///
///   @override
///   void attach(FreshApiClientFactory freshClient) =>
///       _freshClient = freshClient;
///
///   Future<void> signIn(Map<String, Object?> credentials) async {
///     final client = _freshClient();
///     final result = await client.post('/auth/token', body: credentials);
///     if (result case Ok(:final value)) {
///       _accessToken = parseAccessToken(value.body);
///       await storeRefreshToken(value.body);
///       _current = Authenticated(parseIdentity(value.body));
///       _changes.add(_current);
///     }
///   }
///
///   // id, signInPath, refresh, routes, and the rest.
/// }
/// ```
abstract interface class SessionOwner implements SessionContext {
  /// Id of the micro app that owns the session, the same as its
  /// [MicroApp.id].
  String get microAppId;

  /// Full path of the sign-in route, which the micro app [microAppId]
  /// declares and which doesn't require sign-in.
  ///
  /// Core sends signed-out users there when they open a route that requires
  /// sign-in.
  String get signInPath;

  /// Optional access token of the current session, or `null` while the user
  /// is signed out.
  ///
  /// Core reads it for every backend call. It must be non-`null` whenever
  /// [current] is [Authenticated].
  SessionAccessToken? get accessToken;

  /// Gives this owner the factory of fresh clients for its token calls.
  ///
  /// Parameters:
  /// * [freshClient] - The factory to call once per sign-in, refresh, or
  ///   sign-out call.
  ///
  /// Core calls it once per startup, before it initializes this owner's
  /// micro app.
  void attach(FreshApiClientFactory freshClient);

  /// Refreshes the access token, sending the refresh call through a fresh
  /// client.
  ///
  /// Parameters:
  /// * [expired] - The access token that expired or is about to, as Core
  ///   last read it from [accessToken].
  ///
  /// Returns an [Ok] with the new access token, which [accessToken] returns
  /// from then on; an [Err] with a [SessionRefreshRejectedException] when the
  /// refresh token is no longer valid, after ending the session; or an [Err]
  /// with a [SessionRefreshFailedException] for any other failure, which
  /// keeps the session. Should never throw: Core treats a throw as a failure
  /// of type [ApiExceptionType.unknown] and reports it.
  ///
  /// Core runs one refresh at a time, shared by every call waiting for it,
  /// and never before this owner's micro app has initialized.
  Future<Result<SessionAccessToken, SessionRefreshException>> refresh(
    SessionAccessToken expired,
  );
}
