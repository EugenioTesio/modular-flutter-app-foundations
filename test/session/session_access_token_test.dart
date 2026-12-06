// Feature: The access token, the only token the session owner gives Core
// (FR-050, FR-058, FR-082).
import 'package:flutter_test/flutter_test.dart';
import 'package:foundations/foundations.dart';

void main() {
  final expiry = DateTime.utc(2026, 12, 6, 10, 5);

  group('Given two access tokens built from the same values', () {
    test(
      'When they are compared, Then they are equal and share a hash code',
      () {
        // Given
        final first = SessionAccessToken(token: 'access-1', expiresAt: expiry);
        final second = SessionAccessToken(token: 'access-1', expiresAt: expiry);

        // When
        final equal = first == second;

        // Then
        expect(equal, isTrue);
        expect(first.hashCode, second.hashCode);
      },
    );
  });

  group('Given two access tokens that differ in one field', () {
    const base = SessionAccessToken(token: 'a');

    test('When each field is changed in turn, Then none of them is equal', () {
      // Given
      final variants = [
        const SessionAccessToken(token: 'other'),
        SessionAccessToken(token: 'a', expiresAt: expiry),
        const SessionAccessToken(token: 'a', authorizationScheme: 'DPoP'),
      ];

      // When
      final equalities = variants.map((variant) => variant == base);

      // Then
      expect(equalities, everyElement(isFalse));
    });
  });

  group('Given an access token built with only its value', () {
    test('When its defaults are read, '
        'Then the expiry is unknown and the scheme is Bearer', () {
      // Given
      const accessToken = SessionAccessToken(token: 'a');

      // When
      final defaults = (accessToken.expiresAt, accessToken.authorizationScheme);

      // Then
      expect(defaults, (null, 'Bearer'));
    });
  });

  group('Given an access token that looks like a real JWT', () {
    test('When it is printed, Then the token is masked', () {
      // Given
      final accessToken = SessionAccessToken(
        token: 'eyJhbGciOiJIUzI1NiJ9.e30.secret',
        expiresAt: expiry,
      );

      // When
      final printed = accessToken.toString();

      // Then
      expect(printed, isNot(contains('secret')));
      expect(printed, isNot(contains('eyJ')));
      expect(printed, contains('token: ***'));
      expect(printed, contains('authorizationScheme: Bearer'));
    });
  });
}
