// Feature: The session source contract, as the auth micro app implements it
// (FR-003, FR-054, FR-082, FR-083, FR-086).
//
// The sample source and the recording keeper below use Foundations alone,
// which shows that the micro app that owns the login flow needs no Core.
import 'package:flutter_test/flutter_test.dart';
import 'package:foundations/foundations.dart';

import '../support/fakes.dart';

/// Instant at which the sample source receives every token response.
final _receivedAt = DateTime.utc(2026, 12, 4, 10);

/// Address of the sample identity provider.
final _identityProvider = Uri.parse('https://id.example.com');

/// Session source of a sample auth micro app.
final class SampleAuthSessionSource implements SessionSource {
  SessionKeeper? _keeper;

  /// Number of times a keeper was attached.
  int attachCount = 0;

  /// Reasons given to [onSessionEnded], in order.
  final List<SessionEndReason> endedReasons = [];

  /// Tokens revoked after a sign-out, in order.
  final List<SessionTokens> revoked = [];

  SessionKeeper get _attachedKeeper =>
      _keeper ?? (throw StateError('No keeper attached'));

  @override
  String get microAppId => 'auth';

  @override
  String get signInPath => '/auth/sign-in';

  @override
  void attach(SessionKeeper keeper) {
    attachCount++;
    _keeper = keeper;
  }

  /// Signs [userId] in against the identity provider and grants the session.
  Future<void> signIn(String userId) async {
    final client = _attachedKeeper.freshClient(baseUrl: _identityProvider);
    final result = await client.post('/token', body: {'username': userId});
    if (result case Ok(:final value)) {
      final body = value.body! as Map<String, Object?>;
      await _attachedKeeper.grant(
        SessionGrant(
          identity: UserIdentity(userId: userId),
          tokens: SessionTokens(
            accessToken: body['access_token']! as String,
            refreshToken: body['refresh_token']! as String,
            accessTokenExpiresAt: _receivedAt.add(
              Duration(seconds: body['expires_in']! as int),
            ),
          ),
        ),
      );
    }
  }

  @override
  Future<Result<SessionTokens, SessionRefreshException>> refresh(
    SessionTokens tokens,
  ) async {
    final client = _attachedKeeper.freshClient(baseUrl: _identityProvider);
    final result = await client.post(
      '/token/refresh',
      body: {'refresh_token': tokens.refreshToken},
    );
    return switch (result) {
      Ok(:final value) => Ok(
        SessionTokens(
          accessToken:
              (value.body! as Map<String, Object?>)['access_token']! as String,
          refreshToken: tokens.refreshToken,
        ),
      ),
      Err(failure: ApiException(type: ApiExceptionType.unauthorized)) =>
        const Err(SessionRefreshRejectedException()),
      Err(:final failure) => Err(SessionRefreshFailedException(failure)),
    };
  }

  /// Ends the session and revokes the tokens the keeper gives back.
  Future<void> signOut() async {
    final tokens = await _attachedKeeper.signOut();
    if (tokens == null) return;
    final client = _attachedKeeper.freshClient(baseUrl: _identityProvider);
    await client.post('/token/revoke', body: {'token': tokens.refreshToken});
    revoked.add(tokens);
  }

  @override
  void onSessionEnded(SessionEndReason reason) => endedReasons.add(reason);
}

/// Keeper that holds the session in memory and records every fresh client.
final class RecordingSessionKeeper implements SessionKeeper {
  /// Creates a keeper whose fresh clients answer with [respond].
  RecordingSessionKeeper({required this.respond});

  /// Answer that every fresh client gives.
  final Result<ApiResponse, ApiException> Function(ApiRequest request) respond;

  /// Session held right now, if any.
  SessionGrant? held;

  /// Every grant received, in order.
  final List<SessionGrant> grants = [];

  /// Every fresh client handed out, with the base address it was asked for.
  final List<(Uri?, RecordingApiClient)> clients = [];

  @override
  Future<void> grant(SessionGrant grant) async {
    grants.add(grant);
    held = grant;
  }

  @override
  Future<SessionTokens?> signOut() async {
    final tokens = held?.tokens;
    held = null;
    return tokens;
  }

  @override
  ApiClient freshClient({Uri? baseUrl}) {
    final client = RecordingApiClient(respond: respond);
    clients.add((baseUrl, client));
    return client;
  }
}

/// Answers the sample identity provider's token calls.
Result<ApiResponse, ApiException> _tokenEndpoint(ApiRequest request) =>
    switch (request.path) {
      '/token' => Ok(
        ApiResponse(
          statusCode: 200,
          body: {
            'access_token':
                'access-${(request.body! as Map<String, Object?>)['username']}',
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

void main() {
  late SampleAuthSessionSource source;
  late RecordingSessionKeeper keeper;

  setUp(() {
    source = SampleAuthSessionSource();
    keeper = RecordingSessionKeeper(respond: _tokenEndpoint);
  });

  group('Given a sample session source', () {
    test('When the host attaches a keeper, '
        'Then the source is attached once and names its sign-in route', () {
      // When
      source.attach(keeper);

      // Then
      expect(source.attachCount, 1);
      expect(source.microAppId, 'auth');
      expect(source.signInPath, '/auth/sign-in');
    });
  });

  group('Given an attached source', () {
    setUp(() => source.attach(keeper));

    test('When a user signs in, '
        'Then the keeper holds the identity and the tokens, with the expiry '
        'computed from the lifetime at receipt', () async {
      // When
      await source.signIn('u1');

      // Then
      expect(keeper.held?.identity, const UserIdentity(userId: 'u1'));
      expect(keeper.held?.tokens.accessToken, 'access-u1');
      expect(
        keeper.held?.tokens.accessTokenExpiresAt,
        _receivedAt.add(const Duration(minutes: 5)),
      );
    });

    test('When a second grant arrives while a session is held, '
        'Then it replaces the held tokens', () async {
      // Given
      await source.signIn('u1');

      // When
      await source.signIn('u2');

      // Then
      expect(keeper.grants, hasLength(2));
      expect(keeper.held?.identity.userId, 'u2');
      expect(keeper.held?.tokens.accessToken, 'access-u2');
    });

    test('When the user signs out, '
        'Then the keeper returns the held tokens and the source revokes '
        'them', () async {
      // Given
      await source.signIn('u1');
      final heldTokens = keeper.held!.tokens;

      // When
      await source.signOut();

      // Then
      expect(source.revoked, [heldTokens]);
      expect(keeper.held, isNull);
    });

    test('When the user signs out with no session held, '
        'Then the keeper returns null and nothing is revoked', () async {
      // When
      final tokens = await keeper.signOut();
      await source.signOut();

      // Then
      expect(tokens, isNull);
      expect(source.revoked, isEmpty);
    });

    test('When the source signs in, refreshes, and signs out, '
        'Then each call goes through its own fresh client', () async {
      // Given
      await source.signIn('u1');

      // When
      await source.refresh(keeper.held!.tokens);
      await source.signOut();

      // Then
      expect(keeper.clients, hasLength(3));
      expect(
        keeper.clients.map((entry) => entry.$2.requests.length),
        everyElement(1),
      );
      expect(
        keeper.clients.map((entry) => entry.$1),
        everyElement(_identityProvider),
      );
      expect(keeper.clients.map((entry) => entry.$2.requests.single.path), [
        '/token',
        '/token/refresh',
        '/token/revoke',
      ]);
    });

    test('When a refresh succeeds, '
        'Then it returns new tokens that keep the refresh token', () async {
      // Given
      const tokens = SessionTokens(accessToken: 'a1', refreshToken: 'r1');

      // When
      final result = await source.refresh(tokens);

      // Then
      expect(
        result,
        const Ok<SessionTokens, SessionRefreshException>(
          SessionTokens(accessToken: 'access-2', refreshToken: 'r1'),
        ),
      );
    });

    test('When Core reports that it ended the session, '
        'Then the source receives each reason', () {
      // When
      source
        ..onSessionEnded(SessionEndReason.refreshRejected)
        ..onSessionEnded(SessionEndReason.refreshTokenExpired);

      // Then
      expect(source.endedReasons, [
        SessionEndReason.refreshRejected,
        SessionEndReason.refreshTokenExpired,
      ]);
    });
  });

  group('Given an identity provider that rejects or fails refreshes', () {
    test('When the refresh token is rejected, '
        'Then the source returns a rejected refresh', () async {
      // Given
      keeper = RecordingSessionKeeper(
        respond: (_) => const Err(
          ApiException(type: ApiExceptionType.unauthorized, statusCode: 401),
        ),
      );
      source.attach(keeper);

      // When
      final result = await source.refresh(
        const SessionTokens(accessToken: 'a1', refreshToken: 'r1'),
      );

      // Then
      expect(
        result,
        const Err<SessionTokens, SessionRefreshException>(
          SessionRefreshRejectedException(),
        ),
      );
    });

    test('When the provider can not be reached, '
        'Then the source returns a failed refresh with the cause', () async {
      // Given
      const cause = ApiException(type: ApiExceptionType.noConnectivity);
      keeper = RecordingSessionKeeper(respond: (_) => const Err(cause));
      source.attach(keeper);

      // When
      final result = await source.refresh(
        const SessionTokens(accessToken: 'a1', refreshToken: 'r1'),
      );

      // Then
      expect(
        result,
        const Err<SessionTokens, SessionRefreshException>(
          SessionRefreshFailedException(cause),
        ),
      );
    });
  });
}
