// Feature: The session events that the owner announces and Core broadcasts
// (FR-054, FR-058, FR-082).
import 'package:flutter_test/flutter_test.dart';
import 'package:foundations/foundations.dart';

/// Explanations of session events, matched without a default branch.
abstract final class SessionEventExplainer {
  /// Returns a short explanation of [event].
  static String explain(AppSessionEvent event) => switch (event) {
    AppSessionStarted(:final session) => 'started ${session.identity.userId}',
    AppSessionRefreshed(:final session) =>
      'refreshed ${session.identity.userId}',
    AppSessionEnded(:final reason) => 'ended ${reason.name}',
  };
}

void main() {
  const session = AppSession(
    identity: UserIdentity(userId: 'u1'),
    accessToken: 'secret-access',
    refreshToken: 'secret-refresh',
  );

  group('Given one event of each type', () {
    const events = <AppSessionEvent>[
      AppSessionStarted(session),
      AppSessionRefreshed(session),
      AppSessionEnded(AppSessionEndReason.signedOut),
    ];

    test('When they are matched exhaustively, '
        'Then each lands in its own branch', () {
      // When
      final explanations = events.map(SessionEventExplainer.explain).toList();

      // Then
      expect(explanations, ['started u1', 'refreshed u1', 'ended signedOut']);
    });

    test('When they are printed, Then no token appears', () {
      // When
      final printed = events.map((event) => event.toString()).join('\n');

      // Then
      expect(printed, isNot(contains('secret')));
    });
  });

  group('Given events built from equal values', () {
    test('When they are compared, Then equal values give equal events', () {
      // Given
      // ignore: prefer_const_constructors
      final started = AppSessionStarted(session);
      // ignore: prefer_const_constructors
      final ended = AppSessionEnded(AppSessionEndReason.refreshRejected);

      // When
      final equalities = (
        started == const AppSessionStarted(session),
        started == const AppSessionRefreshed(session),
        ended == const AppSessionEnded(AppSessionEndReason.refreshRejected),
        ended == const AppSessionEnded(AppSessionEndReason.signedOut),
      );

      // Then
      expect(equalities, (true, false, true, false));
      expect(started.hashCode, const AppSessionStarted(session).hashCode);
    });
  });
}
