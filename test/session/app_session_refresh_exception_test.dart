// Feature: Refresh failures and session end reasons (FR-053, FR-078, FR-082).
import 'package:flutter_test/flutter_test.dart';
import 'package:foundations/foundations.dart';

/// Matches every refresh failure without a default branch.
String explainRefresh(AppSessionRefreshException failure) => switch (failure) {
  AppSessionRefreshRejectedException() => 'sign in again',
  AppSessionRefreshFailedException(:final cause) => 'retry: ${cause.type.name}',
};

/// Matches every session end reason without a default branch.
String explainEnd(AppSessionEndReason reason) => switch (reason) {
  AppSessionEndReason.signedOut => 'signed out',
  AppSessionEndReason.refreshRejected => 'rejected',
  AppSessionEndReason.refreshTokenExpired => 'expired',
};

void main() {
  group('Given each refresh failure', () {
    const failures = <AppSessionRefreshException>[
      AppSessionRefreshRejectedException(),
      AppSessionRefreshFailedException(
        ApiException(type: ApiExceptionType.noConnectivity),
      ),
    ];

    test('When they are matched exhaustively, '
        'Then each lands in its own branch', () {
      // When
      final explanations = failures.map(explainRefresh).toList();

      // Then
      expect(explanations, ['sign in again', 'retry: noConnectivity']);
    });

    test('When their types are checked, Then every one is an Exception', () {
      // When
      final checked = failures.cast<Object>();

      // Then
      expect(checked, everyElement(isA<Exception>()));
    });
  });

  group('Given a failed refresh with a cause', () {
    const cause = ApiException(
      type: ApiExceptionType.serverError,
      statusCode: 503,
    );

    test('When the cause is read, Then it is the one given', () {
      // Given
      const failure = AppSessionRefreshFailedException(cause);

      // When
      final held = failure.cause;

      // Then
      expect(held, cause);
    });

    test('When two are built from equal causes, Then they are equal', () {
      // Given
      // ignore: prefer_const_constructors
      final first = AppSessionRefreshFailedException(cause);
      const second = AppSessionRefreshFailedException(cause);
      const other = AppSessionRefreshFailedException(
        ApiException(type: ApiExceptionType.timeout),
      );

      // When
      final equalities = (first == second, first == other);

      // Then
      expect(equalities, (true, false));
      expect(first.hashCode, second.hashCode);
    });
  });

  group('Given two rejected refreshes', () {
    test('When they are compared, Then they are equal', () {
      // Given
      // ignore: prefer_const_constructors
      final first = AppSessionRefreshRejectedException();
      const second = AppSessionRefreshRejectedException();

      // When
      final equal = first == second;

      // Then
      expect(equal, isTrue);
      expect(first.hashCode, second.hashCode);
    });
  });

  group('Given each session end reason', () {
    test('When they are matched exhaustively, '
        'Then each lands in its own branch', () {
      // When
      final explanations = AppSessionEndReason.values.map(explainEnd).toList();

      // Then
      expect(explanations, ['signed out', 'rejected', 'expired']);
    });
  });
}
