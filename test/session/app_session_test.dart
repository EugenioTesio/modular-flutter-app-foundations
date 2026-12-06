// Feature: The app session, the value the session owner announces and Core
// keeps (FR-054, FR-058, FR-082).
import 'package:flutter_test/flutter_test.dart';
import 'package:foundations/foundations.dart';

void main() {
  final accessExpiry = DateTime.utc(2026, 12, 6, 10, 5);
  final refreshExpiry = DateTime.utc(2026, 12, 20, 10);
  const user = UserIdentity(userId: 'u1');

  group('Given two sessions built from the same values', () {
    test(
      'When they are compared, Then they are equal and share a hash code',
      () {
        // Given
        final first = AppSession(
          identity: user,
          accessToken: 'access-1',
          refreshToken: 'refresh-1',
          accessTokenExpiresAt: accessExpiry,
          refreshTokenExpiresAt: refreshExpiry,
        );
        final second = AppSession(
          identity: user,
          accessToken: 'access-1',
          refreshToken: 'refresh-1',
          accessTokenExpiresAt: accessExpiry,
          refreshTokenExpiresAt: refreshExpiry,
        );

        // When
        final equal = first == second;

        // Then
        expect(equal, isTrue);
        expect(first.hashCode, second.hashCode);
      },
    );
  });

  group('Given two sessions that differ in one field', () {
    const base = AppSession(
      identity: user,
      accessToken: 'a',
      refreshToken: 'r',
    );

    test('When each field is changed in turn, Then none of them is equal', () {
      // Given
      final variants = [
        base.copyWith(identity: const UserIdentity(userId: 'u2')),
        base.copyWith(accessToken: 'other'),
        base.copyWith(refreshToken: 'other'),
        base.copyWith(accessTokenExpiresAt: accessExpiry),
        base.copyWith(refreshTokenExpiresAt: refreshExpiry),
        base.copyWith(authorizationScheme: 'DPoP'),
      ];

      // When
      final equalities = variants.map((variant) => variant == base);

      // Then
      expect(equalities, everyElement(isFalse));
    });
  });

  group('Given a session built with only the required values', () {
    const session = AppSession(
      identity: user,
      accessToken: 'a',
      refreshToken: 'r',
    );

    test('When its defaults are read, '
        'Then the expiries are unknown and the scheme is Bearer', () {
      // When
      final defaults = (
        session.accessTokenExpiresAt,
        session.refreshTokenExpiresAt,
        session.authorizationScheme,
      );

      // Then
      expect(defaults, (null, null, 'Bearer'));
    });

    test('When it is copied with a new access token, '
        'Then the refresh token and the identity are kept', () {
      // When
      final refreshed = session.copyWith(accessToken: 'a2');

      // Then
      expect(refreshed.accessToken, 'a2');
      expect(refreshed.refreshToken, 'r');
      expect(refreshed.identity, user);
    });
  });

  group('Given a session that holds real-looking tokens', () {
    final session = AppSession(
      identity: const UserIdentity(userId: 'u1', email: 'ana@example.com'),
      accessToken: 'eyJhbGciOiJIUzI1NiJ9.e30.secret-access',
      refreshToken: 'secret-refresh',
      accessTokenExpiresAt: accessExpiry,
    );

    test('When it is printed, '
        'Then the tokens are masked and only the user id is shown', () {
      // When
      final printed = session.toString();

      // Then
      expect(printed, isNot(contains('secret')));
      expect(printed, isNot(contains('eyJ')));
      expect(printed, isNot(contains('ana@example.com')));
      expect(printed, contains('userId: u1'));
      expect(printed, contains('accessToken: ***'));
      expect(printed, contains('refreshToken: ***'));
    });
  });
}
