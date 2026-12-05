// Feature: Session grant, what a session source hands Core when a user signs
// in (FR-054, FR-057, FR-058, FR-082; data-model.md SessionGrant.identity).
import 'package:flutter_test/flutter_test.dart';
import 'package:foundations/foundations.dart';

void main() {
  const identity = UserIdentity(
    userId: 'u-7f3a',
    displayName: 'Ana',
    email: 'ana@example.com',
  );
  const tokens = SessionTokens(
    accessToken: 'access-secret',
    refreshToken: 'refresh-secret',
  );

  group('Given a grant built from an identity and tokens', () {
    const grant = SessionGrant(identity: identity, tokens: tokens);

    test('When its fields are read, Then it holds both unchanged', () {
      // When
      final held = (grant.identity, grant.tokens);

      // Then
      expect(held, (identity, tokens));
    });

    test('When it is printed, Then no token and no personal data appear', () {
      // When
      final printed = grant.toString();

      // Then
      expect(printed, contains('u-7f3a'));
      expect(printed, isNot(contains('access-secret')));
      expect(printed, isNot(contains('refresh-secret')));
      expect(printed, isNot(contains('ana@example.com')));
    });
  });

  group('Given two grants', () {
    test('When they hold equal values, '
        'Then they are equal and share a hash code', () {
      // Given
      // ignore: prefer_const_constructors
      final first = SessionGrant(identity: identity, tokens: tokens);
      const second = SessionGrant(identity: identity, tokens: tokens);

      // When
      final equal = first == second;

      // Then
      expect(equal, isTrue);
      expect(first.hashCode, second.hashCode);
    });

    test('When their identities or tokens differ, Then they are not equal', () {
      // Given
      const grant = SessionGrant(identity: identity, tokens: tokens);
      const otherUser = SessionGrant(
        identity: UserIdentity(userId: 'u-other'),
        tokens: tokens,
      );
      const otherTokens = SessionGrant(
        identity: identity,
        tokens: SessionTokens(accessToken: 'a2', refreshToken: 'r2'),
      );

      // When
      final equalities = (grant == otherUser, grant == otherTokens);

      // Then
      expect(equalities, (false, false));
    });
  });
}
