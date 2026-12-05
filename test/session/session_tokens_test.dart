// Feature: Session tokens, the value a session source hands Core (FR-054,
// FR-058, FR-082; data-model.md SessionGrant.accessToken,
// SessionGrant.refreshToken, SessionGrant.accessTokenExpiresAt,
// SessionGrant.refreshTokenExpiresAt, SessionGrant.authorizationScheme).
import 'package:flutter_test/flutter_test.dart';
import 'package:foundations/foundations.dart';

void main() {
  final accessExpiry = DateTime.utc(2026, 12, 4, 10, 5);
  final refreshExpiry = DateTime.utc(2026, 12, 18, 10);

  group('Given two token sets built from the same values', () {
    test(
      'When they are compared, Then they are equal and share a hash code',
      () {
        // Given
        final first = SessionTokens(
          accessToken: 'access-1',
          refreshToken: 'refresh-1',
          accessTokenExpiresAt: accessExpiry,
          refreshTokenExpiresAt: refreshExpiry,
        );
        final second = SessionTokens(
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

  group('Given two token sets that differ in one field', () {
    const base = SessionTokens(accessToken: 'a', refreshToken: 'r');

    test('When each field is changed in turn, Then none of them is equal', () {
      // Given
      final variants = [
        const SessionTokens(accessToken: 'other', refreshToken: 'r'),
        const SessionTokens(accessToken: 'a', refreshToken: 'other'),
        SessionTokens(
          accessToken: 'a',
          refreshToken: 'r',
          accessTokenExpiresAt: accessExpiry,
        ),
        SessionTokens(
          accessToken: 'a',
          refreshToken: 'r',
          refreshTokenExpiresAt: refreshExpiry,
        ),
        const SessionTokens(
          accessToken: 'a',
          refreshToken: 'r',
          authorizationScheme: 'DPoP',
        ),
      ];

      // When
      final equalities = variants.map((variant) => variant == base);

      // Then
      expect(equalities, everyElement(isFalse));
    });
  });

  group('Given tokens built with only the two required values', () {
    const tokens = SessionTokens(accessToken: 'a', refreshToken: 'r');

    test('When the scheme is read, Then it defaults to Bearer', () {
      // When
      final scheme = tokens.authorizationScheme;

      // Then
      expect(scheme, 'Bearer');
    });

    test('When the expiries are read, Then both are unknown', () {
      // When
      final expiries = (
        tokens.accessTokenExpiresAt,
        tokens.refreshTokenExpiresAt,
      );

      // Then
      expect(expiries, (null, null));
    });
  });

  group('Given tokens with known expiries', () {
    test('When the expiries are read, Then both are kept as given', () {
      // Given
      final tokens = SessionTokens(
        accessToken: 'a',
        refreshToken: 'r',
        accessTokenExpiresAt: accessExpiry,
        refreshTokenExpiresAt: refreshExpiry,
      );

      // When
      final expiries = (
        tokens.accessTokenExpiresAt,
        tokens.refreshTokenExpiresAt,
      );

      // Then
      expect(expiries, (accessExpiry, refreshExpiry));
    });
  });

  group('Given tokens that hold real-looking secrets', () {
    test('When they are printed, Then neither token appears', () {
      // Given
      final tokens = SessionTokens(
        accessToken: 'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiJ1MSJ9.c2lnbmF0dXJl',
        refreshToken: 'refresh-secret-123',
        accessTokenExpiresAt: accessExpiry,
      );

      // When
      final printed = tokens.toString();

      // Then
      expect(printed, isNot(contains('eyJhbGciOiJIUzI1NiJ9')));
      expect(printed, isNot(contains('refresh-secret-123')));
      expect(printed, contains('accessToken: ***'));
      expect(printed, contains('refreshToken: ***'));
      expect(printed, contains('Bearer'));
    });
  });
}
