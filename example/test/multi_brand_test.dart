// Feature: Micro apps brand the app, and their own screens, through their
// single Foundations dependency: brand files, nested brands, the contrast
// gate, and spacing from the nearest brand.
//
// The fixture test/fixtures/forest_brand.json is a copy of the Design
// System's sample Forest brand file. Its spacing scale is wider than the
// white label's (md is 20 instead of 16).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foundations/foundations.dart';

void main() {
  final forestJson = File('test/fixtures/forest_brand.json').readAsStringSync();

  group('Given the Forest brand file', () {
    test('When it is parsed, Then it yields the Forest brand', () {
      // Given
      final json = forestJson;

      // When
      final result = const DsW3cBrandParser().parseJson(json);

      // Then
      expect(result, isA<DsBrandParseSuccess>());
      final brand = (result as DsBrandParseSuccess).brand;
      expect(brand.id, 'forest');
      expect(brand.spacing.md, 20);
    });

    test('When the contrast gate checks it, Then no semantic pair fails', () {
      // Given
      final brand = _ForestBrand.parse(forestJson);

      // When
      final report = DsContrastGate.check(brand);

      // Then
      expect(report.violations, isEmpty, reason: report.violations.join('\n'));
      expect(report.passed, isTrue);
    });
  });

  group('Given the Forest brand file without its md spacing token', () {
    test('When it is parsed, Then it fails and names the missing token', () {
      // Given
      final map = jsonDecode(forestJson) as Map<String, Object?>;
      (map['spacing']! as Map<String, Object?>).remove('md');

      // When
      final result = const DsW3cBrandParser().parseMap(map);

      // Then
      expect(result, isA<DsBrandParseFailure>());
      final exceptions = (result as DsBrandParseFailure).exceptions;
      expect(
        exceptions.map((exception) => (exception.path, exception.type)),
        contains(('spacing.md', DsBrandParseExceptionType.missingToken)),
      );
    });
  });

  group('Given the Forest brand placed at the top level', () {
    testWidgets('When a page reads its tokens and lays out a gap, '
        'Then both follow Forest', (tester) async {
      // Given
      final forest = _ForestBrand.parse(forestJson);
      late BuildContext pageContext;

      // When
      await tester.pumpWidget(
        MaterialApp(
          theme: DsTheme.light(brand: forest),
          darkTheme: DsTheme.dark(brand: forest),
          themeAnimationStyle: AnimationStyle.noAnimation,
          home: Builder(
            builder: (context) {
              pageContext = context;
              return const DsPageScaffold(
                title: 'Accounts',
                body: Column(
                  children: [
                    Text('Checking'),
                    DsGap(DsSpacingStep.md, key: _ForestBrand.gapKey),
                    Text('Savings'),
                  ],
                ),
              );
            },
          ),
        ),
      );

      // Then
      expect(pageContext.dsBrand.id, 'forest');
      expect(pageContext.dsSpacing.md, 20);
      expect(
        pageContext.dsColors,
        DsTheme.light(brand: forest).extension<DsTokens>()!.colors,
      );
      expect(tester.getSize(find.byKey(_ForestBrand.gapKey)).height, 20);
      expect(tester.takeException(), isNull);
    });
  });

  group('Given the white label at the top level and a Forest DsBrandScope '
      "around a micro app's screen", () {
    testWidgets('When both sides read their spacing and lay out gaps, '
        'Then each follows its nearest brand', (tester) async {
      // Given
      final forest = _ForestBrand.parse(forestJson);
      late BuildContext outside;
      late BuildContext inside;

      // When
      await tester.pumpWidget(
        MaterialApp(
          theme: DsTheme.light(),
          themeAnimationStyle: AnimationStyle.noAnimation,
          home: Scaffold(
            body: Column(
              children: [
                Builder(
                  builder: (context) {
                    outside = context;
                    return const DsGap(
                      DsSpacingStep.md,
                      key: _ForestBrand.outsideGapKey,
                    );
                  },
                ),
                DsBrandScope(
                  brand: forest,
                  child: Builder(
                    builder: (context) {
                      inside = context;
                      return Padding(
                        padding: EdgeInsets.all(context.dsSpacing.sm),
                        child: const DsGap(
                          DsSpacingStep.md,
                          key: _ForestBrand.insideGapKey,
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      // Then
      expect(outside.dsBrand.id, DsBrand.whiteLabel.id);
      expect(outside.dsSpacing.md, 16);
      expect(inside.dsBrand.id, 'forest');
      expect(inside.dsSpacing.md, 20);
      expect(tester.getSize(find.byKey(_ForestBrand.outsideGapKey)).height, 16);
      expect(tester.getSize(find.byKey(_ForestBrand.insideGapKey)).height, 20);
      expect(tester.takeException(), isNull);
    });
  });
}

/// Helpers for the Forest brand fixture.
abstract final class _ForestBrand {
  /// Key of the gap on a page under the top-level Forest brand.
  static const gapKey = ValueKey('forest_gap');

  /// Key of the gap outside the Forest scope.
  static const outsideGapKey = ValueKey('outside_gap');

  /// Key of the gap inside the Forest scope.
  static const insideGapKey = ValueKey('inside_gap');

  /// Parses [json] and returns its brand, failing the test when it doesn't
  /// parse.
  static DsBrand parse(String json) =>
      switch (const DsW3cBrandParser().parseJson(json)) {
        DsBrandParseSuccess(:final brand) => brand,
        DsBrandParseFailure(:final exceptions) => fail(exceptions.join('\n')),
      };
}
