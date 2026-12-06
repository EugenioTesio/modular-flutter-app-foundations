// Feature: The session owner and the session broadcast, as the auth micro app
// and the App Shell implement them (FR-003, FR-054, FR-082, FR-083, FR-086).
//
// The sample owner and the in-memory broadcast below use Foundations alone,
// which shows that neither the auth micro app nor the App Shell's broadcast
// needs Core.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:foundations/foundations.dart';

import '../support/fakes.dart';

/// Instant at which the sample owner receives every token response.
final _receivedAt = DateTime.utc(2026, 12, 6, 10);

/// Address of the sample identity provider.
final _identityProvider = Uri.parse('https://id.example.com');

/// Sample auth micro app's session owner.
final class SampleAuthSessionOwner implements AppSessionOwner {
  /// Creates the owner and its stream of session events.
  SampleAuthSessionOwner() : _events = StreamController.broadcast();

  final StreamController<AppSessionEvent> _events;

  FreshApiClientFactory? _freshClient;

  /// Session the owner knows right now, if any.
  AppSession? session;

  /// Number of times Core attached a factory.
  int attachCount = 0;

  /// Reasons given to [onSessionEnded], in order.
  final List<AppSessionEndReason> endedReasons = [];

  /// Refresh tokens revoked after a sign-out, in order.
  final List<String> revoked = [];

  FreshApiClientFactory get _attached =>
      _freshClient ?? (throw StateError('No factory attached'));

  @override
  String get microAppId => 'auth';

  @override
  String get signInPath => '/auth/sign-in';

  @override
  Stream<AppSessionEvent> get sessionEvents => _events.stream;

  @override
  void attach(FreshApiClientFactory freshClient, AppSession? restored) {
    attachCount++;
    _freshClient = freshClient;
    session = restored;
  }

  /// Signs [userId] in against the identity provider and announces the new
  /// session.
  Future<void> signIn(String userId) async {
    final client = _attached(baseUrl: _identityProvider);
    final result = await client.post('/token', body: {'username': userId});
    if (result case Ok(:final value)) {
      final body = value.body! as Map<String, Object?>;
      final started = AppSession(
        identity: UserIdentity(userId: userId),
        accessToken: body['access_token']! as String,
        refreshToken: body['refresh_token']! as String,
        accessTokenExpiresAt: _receivedAt.add(
          Duration(seconds: body['expires_in']! as int),
        ),
      );
      session = started;
      _events.add(AppSessionStarted(started));
    }
  }

  @override
  Future<Result<AppSession, AppSessionRefreshException>> refresh(
    AppSession current,
  ) async {
    final client = _attached(baseUrl: _identityProvider);
    final result = await client.post(
      '/token/refresh',
      body: {'refresh_token': current.refreshToken},
    );
    switch (result) {
      case Ok(:final value):
        final refreshed = current.copyWith(
          accessToken:
              (value.body! as Map<String, Object?>)['access_token']! as String,
        );
        session = refreshed;
        return Ok(refreshed);
      case Err(failure: ApiException(type: ApiExceptionType.unauthorized)):
        return const Err(AppSessionRefreshRejectedException());
      case Err(:final failure):
        return Err(AppSessionRefreshFailedException(failure));
    }
  }

  /// Revokes the session's refresh token and announces the sign-out.
  Future<void> signOut() async {
    final current = session;
    if (current == null) return;
    session = null;
    _events.add(const AppSessionEnded(AppSessionEndReason.signedOut));
    final client = _attached(baseUrl: _identityProvider);
    await client.post('/token/revoke', body: {'token': current.refreshToken});
    revoked.add(current.refreshToken);
  }

  @override
  void onSessionEnded(AppSessionEndReason reason) {
    session = null;
    endedReasons.add(reason);
  }
}

/// Session broadcast as an App Shell implements it, in memory.
final class InMemoryAppSessionBroadcast extends AppSessionBroadcast {
  final StreamController<AppSessionEvent> _controller =
      StreamController.broadcast(sync: true);

  @override
  Stream<AppSessionEvent> get events => _controller.stream;

  @override
  void broadcast(AppSessionEvent event) => _controller.add(event);

  @override
  Future<void> close() => _controller.close();
}

/// Factory that records every fresh client it hands out.
final class RecordingFreshClients {
  /// Creates a factory whose clients answer with [respond].
  RecordingFreshClients({required this.respond});

  /// Answer that every fresh client gives.
  final Result<ApiResponse, ApiException> Function(ApiRequest request) respond;

  /// Every fresh client handed out, with the base address it was asked for.
  final List<(Uri?, RecordingApiClient)> clients = [];

  /// Returns a new recording client, as Core's factory would.
  ApiClient create({Uri? baseUrl}) {
    final client = RecordingApiClient(respond: respond);
    clients.add((baseUrl, client));
    return client;
  }
}

/// Answers of the sample identity provider's token calls.
abstract final class SampleTokenEndpoint {
  /// Returns the provider's answer to [request].
  static Result<ApiResponse, ApiException> answer(ApiRequest request) =>
      switch (request.path) {
        '/token' => Ok(
          ApiResponse(
            statusCode: 200,
            body: {
              'access_token':
                  'access-'
                  '${(request.body! as Map<String, Object?>)['username']}',
              'refresh_token': 'refresh-1',
              'expires_in': 300,
            },
          ),
        ),
        '/token/refresh' => const Ok(
          ApiResponse(statusCode: 200, body: {'access_token': 'access-2'}),
        ),
        _ => const Ok(ApiResponse(statusCode: 204)),
      };
}

void main() {
  late SampleAuthSessionOwner owner;
  late RecordingFreshClients fresh;
  late InMemoryAppSessionBroadcast broadcast;
  late List<AppSessionEvent> broadcastEvents;
  late StreamSubscription<AppSessionEvent> pipe;

  setUp(() {
    owner = SampleAuthSessionOwner();
    fresh = RecordingFreshClients(respond: SampleTokenEndpoint.answer);
    broadcast = InMemoryAppSessionBroadcast();
    broadcastEvents = [];
    broadcast.events.listen(broadcastEvents.add);
    // The App Shell pipes the owner's events into its broadcast.
    pipe = owner.sessionEvents.listen(broadcast.broadcast);
  });

  tearDown(() async {
    await pipe.cancel();
    await broadcast.close();
  });

  group('Given a sample session owner', () {
    test('When Core attaches a factory and a restored session, '
        'Then the owner keeps the session and names its sign-in route', () {
      // Given
      const restored = AppSession(
        identity: UserIdentity(userId: 'u1'),
        accessToken: 'a0',
        refreshToken: 'r0',
      );

      // When
      owner.attach(fresh.create, restored);

      // Then
      expect(owner.attachCount, 1);
      expect(owner.session, restored);
      expect(owner.microAppId, 'auth');
      expect(owner.signInPath, '/auth/sign-in');
    });
  });

  group('Given an attached owner whose events the App Shell broadcasts', () {
    setUp(() => owner.attach(fresh.create, null));

    test('When a user signs in, '
        'Then the broadcast carries the session, with the expiry computed '
        'from the lifetime at receipt', () async {
      // When
      await owner.signIn('u1');
      await pumpEventQueue();

      // Then
      final started = broadcastEvents.single as AppSessionStarted;
      expect(started.session.identity, const UserIdentity(userId: 'u1'));
      expect(started.session.accessToken, 'access-u1');
      expect(
        started.session.accessTokenExpiresAt,
        _receivedAt.add(const Duration(minutes: 5)),
      );
    });

    test('When a second user signs in while a session is held, '
        'Then a second start is broadcast with no end in between', () async {
      // Given
      await owner.signIn('u1');

      // When
      await owner.signIn('u2');
      await pumpEventQueue();

      // Then
      expect(broadcastEvents.map(SessionEventNames.of), [
        'started u1',
        'started u2',
      ]);
    });

    test('When the user signs out, '
        'Then the end is broadcast and the owner revokes its own refresh '
        'token', () async {
      // Given
      await owner.signIn('u1');

      // When
      await owner.signOut();
      await pumpEventQueue();

      // Then
      expect(
        broadcastEvents.last,
        const AppSessionEnded(AppSessionEndReason.signedOut),
      );
      expect(owner.revoked, ['refresh-1']);
      expect(owner.session, isNull);
    });

    test('When the user signs out with no session held, '
        'Then nothing is broadcast or revoked', () async {
      // When
      await owner.signOut();
      await pumpEventQueue();

      // Then
      expect(broadcastEvents, isEmpty);
      expect(owner.revoked, isEmpty);
    });

    test('When the owner signs in, refreshes, and signs out, '
        'Then each call goes through its own fresh client', () async {
      // Given
      await owner.signIn('u1');

      // When
      await owner.refresh(owner.session!);
      await owner.signOut();

      // Then
      expect(fresh.clients, hasLength(3));
      expect(
        fresh.clients.map((entry) => entry.$2.requests.length),
        everyElement(1),
      );
      expect(
        fresh.clients.map((entry) => entry.$1),
        everyElement(_identityProvider),
      );
      expect(fresh.clients.map((entry) => entry.$2.requests.single.path), [
        '/token',
        '/token/refresh',
        '/token/revoke',
      ]);
    });

    test('When a refresh succeeds, '
        'Then it returns the session with the new access token, keeps the '
        'refresh token, and broadcasts nothing itself', () async {
      // Given
      const current = AppSession(
        identity: UserIdentity(userId: 'u1'),
        accessToken: 'a1',
        refreshToken: 'r1',
      );

      // When
      final result = await owner.refresh(current);
      await pumpEventQueue();

      // Then
      expect(
        result,
        Ok<AppSession, AppSessionRefreshException>(
          current.copyWith(accessToken: 'access-2'),
        ),
      );
      expect(broadcastEvents, isEmpty);
    });

    test('When Core reports that it ended the session, '
        'Then the owner forgets the session and receives each reason', () {
      // When
      owner
        ..onSessionEnded(AppSessionEndReason.refreshRejected)
        ..onSessionEnded(AppSessionEndReason.refreshTokenExpired);

      // Then
      expect(owner.endedReasons, [
        AppSessionEndReason.refreshRejected,
        AppSessionEndReason.refreshTokenExpired,
      ]);
      expect(owner.session, isNull);
    });
  });

  group('Given an identity provider that rejects or fails refreshes', () {
    const current = AppSession(
      identity: UserIdentity(userId: 'u1'),
      accessToken: 'a1',
      refreshToken: 'r1',
    );

    test('When the refresh token is rejected, '
        'Then the owner returns a rejected refresh', () async {
      // Given
      fresh = RecordingFreshClients(
        respond: (_) => const Err(
          ApiException(type: ApiExceptionType.unauthorized, statusCode: 401),
        ),
      );
      owner.attach(fresh.create, current);

      // When
      final result = await owner.refresh(current);

      // Then
      expect(
        result,
        const Err<AppSession, AppSessionRefreshException>(
          AppSessionRefreshRejectedException(),
        ),
      );
    });

    test('When the provider can not be reached, '
        'Then the owner returns a failed refresh with the cause', () async {
      // Given
      const cause = ApiException(type: ApiExceptionType.noConnectivity);
      fresh = RecordingFreshClients(respond: (_) => const Err(cause));
      owner.attach(fresh.create, current);

      // When
      final result = await owner.refresh(current);

      // Then
      expect(
        result,
        const Err<AppSession, AppSessionRefreshException>(
          AppSessionRefreshFailedException(cause),
        ),
      );
    });
  });

  group('Given a broadcast that Core also writes to', () {
    test('When Core broadcasts a refresh and an end, '
        'Then every listener receives the events in order', () async {
      // Given
      const session = AppSession(
        identity: UserIdentity(userId: 'u1'),
        accessToken: 'a2',
        refreshToken: 'r1',
      );
      final secondListener = <AppSessionEvent>[];
      broadcast.events.listen(secondListener.add);

      // When
      broadcast
        ..broadcast(const AppSessionRefreshed(session))
        ..broadcast(const AppSessionEnded(AppSessionEndReason.refreshRejected));
      await pumpEventQueue();

      // Then
      const expected = [
        AppSessionRefreshed(session),
        AppSessionEnded(AppSessionEndReason.refreshRejected),
      ];
      expect(broadcastEvents, expected);
      expect(secondListener, expected);
    });
  });
}

/// Short names of session events, for order checks.
abstract final class SessionEventNames {
  /// Returns `started <userId>`, `refreshed <userId>`, or `ended <reason>`.
  static String of(AppSessionEvent event) => switch (event) {
    AppSessionStarted(:final session) => 'started ${session.identity.userId}',
    AppSessionRefreshed(:final session) =>
      'refreshed ${session.identity.userId}',
    AppSessionEnded(:final reason) => 'ended ${reason.name}',
  };
}
