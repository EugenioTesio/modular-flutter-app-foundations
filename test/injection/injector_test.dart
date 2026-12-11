// Feature: Injector.I reaches the injector the host initialized, and only the
// holder of its InjectorInstance disposes it.
import 'package:flutter_test/flutter_test.dart';
import 'package:foundations/foundations.dart';

import '../support/fakes.dart';
import '../support/reference_injector.dart';
import '../support/reference_inter_module_communication.dart';
import '../support/sample_micro_apps.dart';

void main() {
  group('Given no initialized injector', () {
    test('When Injector.I is read, '
        'Then it throws InjectorNotInitializedException', () {
      // Given: nothing initialized.

      // When
      Object? read() => Injector.I;

      // Then
      expect(Injector.isInitialized, isFalse);
      expect(read, throwsA(isA<InjectorNotInitializedException>()));
      expect(
        () => Injector.instance,
        throwsA(isA<InjectorNotInitializedException>()),
      );
    });

    test('When a container bootstraps, Then it throws '
        'InjectorNotInitializedException and initializes nothing', () async {
      // Given
      final journal = <String>[];
      final communication = ReferenceInterModuleCommunication();
      final container = ModularAppContainer(
        microApps: [SampleMicroApps.home(journal: journal)],
      );

      // When
      final bootstrapping = container.bootstrap(
        communication: communication,
        contextFor: FakeMicroAppContexts.factory(communication: communication),
      );

      // Then
      await expectLater(
        bootstrapping,
        throwsA(isA<InjectorNotInitializedException>()),
      );
      expect(journal, isEmpty);
    });
  });

  group('Given an initialized injector', () {
    late ReferenceInjector injector;
    late InjectorInstance instance;

    setUp(() {
      injector = ReferenceInjector();
      instance = Injector.init(injector);
    });

    tearDown(() async {
      instance.dispose();
      await injector.reset();
    });

    test('When Injector.I is read, Then it is the initialized injector', () {
      // Given: the initialized injector.

      // When
      final current = Injector.I;

      // Then
      expect(Injector.isInitialized, isTrue);
      expect(current, same(injector));
      expect(Injector.instance, same(injector));
    });

    test('When another injector is initialized, '
        'Then it throws InjectorAlreadyInitializedException', () {
      // Given: the initialized injector.

      // When
      Object? initAgain() => Injector.init(ReferenceInjector());

      // Then
      expect(initAgain, throwsA(isA<InjectorAlreadyInitializedException>()));
      expect(Injector.I, same(injector));
    });

    test(
      'When the instance is disposed, '
      'Then Injector.I throws again and a new injector can be initialized',
      () {
        // Given: the initialized injector.

        // When
        instance.dispose();

        // Then
        expect(
          () => Injector.I,
          throwsA(isA<InjectorNotInitializedException>()),
        );
        final next = ReferenceInjector();
        instance = Injector.init(next);
        expect(Injector.I, same(next));
      },
    );

    test('When a stale instance is disposed, '
        'Then the current injector stays initialized', () {
      // Given
      instance.dispose();
      final stale = instance;
      final next = ReferenceInjector();
      instance = Injector.init(next);

      // When
      stale.dispose();

      // Then
      expect(Injector.I, same(next));
    });
  });
}
