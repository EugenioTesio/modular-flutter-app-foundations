// Feature: The session owner, as the auth micro app implements it (FR-003,
// FR-054, FR-055, FR-082, FR-083, FR-086).
//
// The sample owner below uses Foundations alone, which shows that the auth
// micro app needs no Core.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:foundations/foundations.dart';

import '../support/fakes.dart';

/// Instant at which the sample owner receives every token response.
final _receivedAt = DateTime.utc(2026, 12, 6, 10);

/// Address of the sample identity provider.
final _identityProvider = Uri.parse('https://id.example.com');

/// Sample auth micro app's session owner, which keeps its tokens in memory.
final class SampleAuthSessionOwner implements SessionOwner {
  final StreamController<SessionState> _changes = StreamController.broadcast(
    sync: true,
  );

  FreshApiClientFactory? _freshClient;

  SessionState _current = const Unauthenticated();

  SessionAccessToken? _accessToken;

  /// Refresh token of the current session, which never leaves the owner.
  String? refreshToken;

  /// Number of times Core attached a factory.
  int attachCount = 0;

  /// Refresh tokens revoked after a sign-out, in order.
  final List<String> revoked = [];

  FreshApiClientFactory get _attached =>
      _freshClient ?? (throw StateError('No factory attached'));

  @override
  String get microAppId => 'auth';

  @override
  String get signInPath => '/auth/sign-in';

  @override
  SessionState get current => _current;

  @override
  Stream<SessionState> get changes => _changes.stream;

  @override
  SessionAccessToken? get accessToken => _accessToken;

  @override
  void attach(FreshApiClientFactory freshClient) {
    attachCount++;
    _freshClient = freshClient;
  }

  /// Signs [userId] in against the identity provider and publishes the
  /// signed-in state.
  Future<void> signIn(String userId) async {
    final client = _attached(baseUrl: _identityProvider);
    final result = await client.post('/token', body: {'username': userId});
    if (result case Ok(:final value)) {
      final body = value.body! as Map<String, Object?>;
      _accessToken = SessionAccessToken(
        token: body['access_token']! as String,
        expiresAt: _receivedAt.add(
          Duration(seconds: body['expires_in']! as int),
        ),
      );
      refreshToken = body['refresh_token']! as String;
      _publish(Authenticated(UserIdentity(userId: userId)));
    }
  }

  @override
  Future<Result<SessionAccessToken, SessionRefreshException>> refresh(
    SessionAccessToken expired,
  ) async {
    final client = _attached(baseUrl: _identityProvider);
    final result = await client.post(
      '/token/refresh',
      body: {'refresh_token': refreshToken},
    );
    switch (result) {
      case Ok(:final value):
        final refreshed = SessionAccessToken(
          token:
              (value.body! as Map<String, Object?>)['access_token']! as String,
        );
        _accessToken = refreshed;
        return Ok(refreshed);
      case Err(failure: ApiException(type: ApiExceptionType.unauthorized)):
        _end();
        return const Err(SessionRefreshRejectedException());
      case Err(:final failure):
        return Err(SessionRefreshFailedException(failure));
    }
  }

  /// Ends the session, then revokes its refresh token.
  Future<void> signOut() async {
    final token = refreshToken;
    if (token == null) return;
    _end();
    final client = _attached(baseUrl: _identityProvider);
    await client.post('/token/revoke', body: {'token': token});
    revoked.add(token);
  }

  void _end() {
    _accessToken = null;
    refreshToken = null;
    _publish(const Unauthenticated());
  }

  void _publish(SessionState state) {
    _current = state;
    _changes.add(state);
  }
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
  late List<SessionState> published;
  late StreamSubscription<SessionState> listener;

  setUp(() {
    owner = SampleAuthSessionOwner();
    fresh = RecordingFreshClients(respond: SampleTokenEndpoint.answer);
    published = [];
    // Every micro app reads the owner as its session context.
    final SessionContext session = owner;
    listener = session.changes.listen(published.add);
  });

  tearDown(() => listener.cancel());

  group('Given a sample session owner', () {
    test('When Core attaches a factory, '
        'Then the owner is attached once, signed out, and names its sign-in '
        'route', () {
      // When
      owner.attach(fresh.create);

      // Then
      expect(owner.attachCount, 1);
      expect(owner.current, const Unauthenticated());
      expect(owner.accessToken, isNull);
      expect(owner.microAppId, 'auth');
      expect(owner.signInPath, '/auth/sign-in');
    });
  });

  group('Given an attached owner', () {
    setUp(() => owner.attach(fresh.create));

    test('When a user signs in, '
        'Then the session context publishes only the identity, and the '
        'access token expires after its lifetime at receipt', () async {
      // When
      await owner.signIn('u1');

      // Then
      expect(published, [const Authenticated(UserIdentity(userId: 'u1'))]);
      expect(owner.current, published.single);
      expect(owner.accessToken?.token, 'access-u1');
      expect(
        owner.accessToken?.expiresAt,
        _receivedAt.add(const Duration(minutes: 5)),
      );
    });

    test(
      'When a second user signs in while a session is held, '
      'Then the context switches users with no sign-out in between',
      () async {
        // Given
        await owner.signIn('u1');

        // When
        await owner.signIn('u2');

        // Then
        expect(published, [
          const Authenticated(UserIdentity(userId: 'u1')),
          const Authenticated(UserIdentity(userId: 'u2')),
        ]);
        expect(owner.accessToken?.token, 'access-u2');
      },
    );

    test('When the user signs out, '
        'Then the context publishes the signed-out state and the owner '
        'revokes its own refresh token', () async {
      // Given
      await owner.signIn('u1');

      // When
      await owner.signOut();

      // Then
      expect(published.last, const Unauthenticated());
      expect(owner.accessToken, isNull);
      expect(owner.revoked, ['refresh-1']);
    });

    test('When the user signs out with no session held, '
        'Then nothing is published or revoked', () async {
      // When
      await owner.signOut();

      // Then
      expect(published, isEmpty);
      expect(owner.revoked, isEmpty);
    });

    test('When the owner signs in, refreshes, and signs out, '
        'Then each call goes through its own fresh client', () async {
      // Given
      await owner.signIn('u1');

      // When
      await owner.refresh(owner.accessToken!);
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
        'Then it returns the new access token, which the owner gives from '
        'then on, and the session state does not change', () async {
      // Given
      await owner.signIn('u1');
      published.clear();

      // When
      final result = await owner.refresh(owner.accessToken!);

      // Then
      expect(
        result,
        const Ok<SessionAccessToken, SessionRefreshException>(
          SessionAccessToken(token: 'access-2'),
        ),
      );
      expect(owner.accessToken, const SessionAccessToken(token: 'access-2'));
      expect(published, isEmpty);
    });
  });

  group('Given an identity provider that rejects or fails refreshes', () {
    test('When the refresh token is rejected, '
        'Then the owner ends the session and returns a rejected '
        'refresh', () async {
      // Given
      owner.attach(fresh.create);
      await owner.signIn('u1');
      fresh.clients.clear();
      final rejecting = RecordingFreshClients(
        respond: (_) => const Err(
          ApiException(type: ApiExceptionType.unauthorized, statusCode: 401),
        ),
      );
      owner.attach(rejecting.create);

      // When
      final result = await owner.refresh(owner.accessToken!);

      // Then
      expect(
        result,
        const Err<SessionAccessToken, SessionRefreshException>(
          SessionRefreshRejectedException(),
        ),
      );
      expect(published.last, const Unauthenticated());
      expect(owner.accessToken, isNull);
    });

    test('When the provider can not be reached, '
        'Then the owner returns a failed refresh and keeps the '
        'session', () async {
      // Given
      owner.attach(fresh.create);
      await owner.signIn('u1');
      const cause = ApiException(type: ApiExceptionType.noConnectivity);
      owner.attach(
        RecordingFreshClients(respond: (_) => const Err(cause)).create,
      );

      // When
      final result = await owner.refresh(owner.accessToken!);

      // Then
      expect(
        result,
        const Err<SessionAccessToken, SessionRefreshException>(
          SessionRefreshFailedException(cause),
        ),
      );
      expect(owner.current, const Authenticated(UserIdentity(userId: 'u1')));
      expect(owner.accessToken?.token, 'access-u1');
    });
  });
}
