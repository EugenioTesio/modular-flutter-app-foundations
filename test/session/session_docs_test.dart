// Feature: The token rule is stated where micro app developers read it
// (FR-083, FR-058). Tokens flow only from the session source to Core, and
// from Core to the backend.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Reads the dartdoc of a source file as one line of prose.
abstract final class DocProse {
  /// Returns every `///` line of the file at [path], without the slashes,
  /// joined with single spaces.
  static String of(String path) =>
      File(path)
          .readAsLinesSync()
          .map((line) => line.trimLeft())
          .where((line) => line.startsWith('///'))
          .map((line) => line.substring(3).trim())
          .join(' ')
          .replaceAll(RegExp(r'\s+'), ' ');
}

void main() {
  group('Given the documentation of the session contracts', () {
    const files = [
      'lib/src/capabilities/session_context.dart',
      'lib/src/capabilities/api_client.dart',
      'lib/src/session/session_source.dart',
    ];

    for (final path in files) {
      test('When $path is read, Then it states the token rule', () {
        // Given
        final prose = DocProse.of(path);

        // When
        final statesRule =
            prose.contains(
              'tokens flow only from the session source to Core, '
              'and from Core to the backend',
            ) ||
            prose.contains(
              'Tokens flow only from the session source to Core, '
              'and from Core to the backend',
            );

        // Then
        expect(statesRule, isTrue, reason: '$path must state the token rule');
      });
    }
  });
}
