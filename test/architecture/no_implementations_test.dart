// Feature: Foundations holds contracts and never implements them.
// Every implementation lives in Core (or, for the contracts a micro app
// offers, in that micro app). A concrete class under lib/ may not implement,
// extend, or mix in a contract, and may implement nothing but `Exception`.
// Contracts are the `abstract` or `interface` classes that are not `final`.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Scanner that finds the classes of a Foundations source that implement a
/// contract.
abstract final class ContractImplementationScanner {
  static final _comment = RegExp(r'//.*$', multiLine: true);
  static final _declaration = RegExp(
    r'^((?:(?:abstract|base|final|interface|sealed|mixin)\s+)*)class\s+(\w+)'
    r'([^{]*)\{',
    multiLine: true,
  );
  static final _typeName = RegExp(r'^\s*(\w+)');

  /// Returns the names of the contracts declared in [sources]: the
  /// `abstract` or `interface` classes that are not `final`.
  static Set<String> contractsIn(Iterable<String> sources) => {
    for (final source in sources)
      for (final match in _declaration.allMatches(_stripped(source)))
        if (_isContract(match.group(1)!)) match.group(2)!,
  };

  /// Returns `Name implements X` for every concrete class in [source] that
  /// implements, extends, or mixes in one of [contracts], or implements
  /// anything but `Exception`.
  static List<String> offendersIn(String source, Set<String> contracts) => [
    for (final match in _declaration.allMatches(_stripped(source)))
      if (!_isAbstract(match.group(1)!))
        for (final supertype in _supertypes(match.group(3)!))
          if (contracts.contains(supertype.name) ||
              (supertype.clause == 'implements' &&
                  supertype.name != 'Exception'))
            '${match.group(2)} ${supertype.clause} ${supertype.name}',
  ];

  static String _stripped(String source) => source.replaceAll(_comment, '');

  static bool _isAbstract(String modifiers) =>
      RegExp(r'\b(?:abstract|interface|sealed|mixin)\b').hasMatch(modifiers);

  static bool _isContract(String modifiers) =>
      RegExp(r'\b(?:abstract|interface)\b').hasMatch(modifiers) &&
      !RegExp(r'\bfinal\b').hasMatch(modifiers);

  static List<({String clause, String name})> _supertypes(String header) {
    final clauses = RegExp(
      r'\b(extends|with|implements)\b([\s\S]*?)(?=\b(?:extends|with|implements)\b|$)',
    ).allMatches(header);
    return [
      for (final clause in clauses)
        for (final type in _topLevelTypes(clause.group(2)!))
          if (_typeName.firstMatch(type) case final name?)
            (clause: clause.group(1)!, name: name.group(1)!),
    ];
  }

  // Splits `A<B, C>, D` into `A<B, C>` and `D`.
  static List<String> _topLevelTypes(String list) {
    final types = <String>[];
    var depth = 0;
    var start = 0;
    for (var i = 0; i < list.length; i++) {
      switch (list[i]) {
        case '<':
          depth++;
        case '>':
          depth--;
        case ',' when depth == 0:
          types.add(list.substring(start, i));
          start = i + 1;
      }
    }
    return [
      ...types,
      list.substring(start),
    ].where((type) => type.trim().isNotEmpty).toList();
  }
}

void main() {
  group('Given a source with a concrete class that implements a contract', () {
    test('When it is scanned, Then the class is reported', () {
      // Given
      const contract = '''
abstract interface class Analytics {
  void logEvent(String name);
}
''';
      const source = '''
/// Not allowed in Foundations: belongs in Core.
final class ConsoleAnalytics implements Analytics {
  @override
  void logEvent(String name) {}
}

final class TrackedException implements Exception {}

sealed class Outcome {}

final class Done extends Outcome {}
''';

      // When
      final contracts = ContractImplementationScanner.contractsIn([contract]);
      final offenders = ContractImplementationScanner.offendersIn(
        source,
        contracts,
      );

      // Then
      expect(contracts, {'Analytics'});
      expect(offenders, ['ConsoleAnalytics implements Analytics']);
    });

    test('When a concrete class extends a contract or implements a type '
        'from elsewhere, Then both are reported', () {
      // Given
      const source = '''
abstract class InjectorAbstraction {}

class InjectorImpl extends InjectorAbstraction {}

final class Holder implements Comparable<Holder> {}
''';

      // When
      final offenders = ContractImplementationScanner.offendersIn(
        source,
        ContractImplementationScanner.contractsIn([source]),
      );

      // Then
      expect(offenders, [
        'InjectorImpl extends InjectorAbstraction',
        'Holder implements Comparable',
      ]);
    });
  });

  group('Given the Dart files under lib/', () {
    test('When each file is scanned, Then no class implements a contract', () {
      // Given
      final files = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart'))
          .toList();
      final contracts = ContractImplementationScanner.contractsIn(
        files.map((file) => file.readAsStringSync()),
      );

      // When
      final offenders = [
        for (final file in files)
          for (final offender in ContractImplementationScanner.offendersIn(
            file.readAsStringSync(),
            contracts,
          ))
            '${file.path}: $offender',
      ];

      // Then
      expect(contracts, containsAll(['Analytics', 'InjectorAbstraction']));
      expect(offenders, isEmpty);
    });
  });
}
