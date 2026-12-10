// Feature: The reference injector keeps the prior art's behavior: null when
// nothing is registered, no effect without override, replacement with it,
// and named instances kept apart.
import 'package:flutter_test/flutter_test.dart';

import '../support/reference_injector.dart';

void main() {
  group('Given an empty injector', () {
    late ReferenceInjector injector;

    setUp(() => injector = ReferenceInjector());

    tearDown(() => injector.reset());

    test(
      'When a type that is not registered is read, Then it is null',
      () async {
        // Given: the empty injector.

        // When
        final value = injector.get<String>();
        final named = injector.get<String>(instanceName: 'accounts');
        final asynchronous = await injector.getAsync<String>();

        // Then
        expect(value, isNull);
        expect(named, isNull);
        expect(asynchronous, isNull);
      },
    );

    test('When a type is registered twice without override, '
        'Then the first registration stays', () {
      // Given
      injector.registerSingleton<String>('first');

      // When
      final returned = injector.registerSingleton<String>('second');
      injector.registerFactory<String>(() => 'third');

      // Then
      expect(returned, 'first');
      expect(injector.get<String>(), 'first');
    });

    test('When a type is registered again with override, '
        'Then the new registration replaces it', () {
      // Given
      injector.registerSingleton<String>('first');

      // When
      injector.registerLazySingleton<String>(() => 'second', override: true);

      // Then
      expect(injector.get<String>(), 'second');
    });

    test('When one type is registered under two names, '
        'Then each name keeps its own instance', () {
      // Given
      injector
        ..registerSingleton<String>('accounts value', instanceName: 'accounts')
        ..registerSingleton<String>(
          'transfers value',
          instanceName: 'transfers',
        );

      // When
      final accounts = injector.get<String>(instanceName: 'accounts');
      final transfers = injector.get<String>(instanceName: 'transfers');

      // Then
      expect(accounts, 'accounts value');
      expect(transfers, 'transfers value');
      expect(injector.get<String>(), isNull);
    });

    test('When a named registration is overridden, '
        'Then only that name changes', () {
      // Given
      injector
        ..registerSingleton<String>('accounts value', instanceName: 'accounts')
        ..registerSingleton<String>(
          'transfers value',
          instanceName: 'transfers',
        );

      // When
      injector.registerSingleton<String>(
        'replaced',
        instanceName: 'accounts',
        override: true,
      );

      // Then
      expect(injector.get<String>(instanceName: 'accounts'), 'replaced');
      expect(
        injector.get<String>(instanceName: 'transfers'),
        'transfers value',
      );
    });

    test('When nothing matches an unregister, Then nothing happens', () async {
      // Given: the empty injector.

      // When
      final unregistering = injector.unregister<String>(instanceName: 'x');

      // Then
      await expectLater(unregistering, completes);
    });
  });
}
