// Feature: A host that forgets a contract fails to compile (data-model.md
// "MicroAppContext": every field is required; quickstart.md V5), and a
// context registers itself and its capabilities under a micro app's id.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foundations/foundations.dart';

import '../support/fakes.dart';
import '../support/reference_injector.dart';
import '../support/reference_inter_module_communication.dart';

/// A context with one fresh fake for every contract.
MicroAppContext _context() => MicroAppContext(
  communication: ReferenceInterModuleCommunication(),
  apiClient: RecordingApiClient(),
  analytics: const NoOpAnalytics(),
  crashReporter: const NoOpCrashReporter(),
  logger: const NoOpAppLogger(),
  featureFlags: InMemoryFeatureFlags(),
  keyValueStore: InMemoryKeyValueStore(declaredKeys: const {}),
  secureKeyValueStore: InMemorySecureKeyValueStore(declaredKeys: const {}),
  navigator: FakeAppNavigator(),
  session: FakeSessionContext(),
  devicePermissions: FakeDevicePermissions(),
  appInfo: const FakeAppInfo(),
);

void main() {
  group('Given a MicroAppContext built without one contract', () {
    test('When the fixture is analyzed, '
        'Then the analyzer reports only missing_required_argument for it', () {
      // Given
      const fixture = 'test/fixtures/missing_contract_fixture.dart';

      // When
      final result = Process.runSync('dart', [
        'analyze',
        '--format=machine',
        fixture,
      ]);

      // Then
      final errors = '${result.stdout}'
          .split('\n')
          .where((line) => line.startsWith('ERROR|'))
          .toList();
      expect(errors, hasLength(1), reason: '${result.stdout}');
      expect(errors.single, contains('MISSING_REQUIRED_ARGUMENT'));
      expect(errors.single, contains("'appInfo'"));
    }, timeout: const Timeout(Duration(minutes: 2)));
  });

  group('Given every contract', () {
    test('When a MicroAppContext is built, '
        'Then each field holds the contract it was given', () {
      // Given
      final communication = ReferenceInterModuleCommunication();
      final apiClient = RecordingApiClient();
      const analytics = NoOpAnalytics();
      const crashReporter = NoOpCrashReporter();
      const logger = NoOpAppLogger();
      final featureFlags = InMemoryFeatureFlags();
      final keyValueStore = InMemoryKeyValueStore(declaredKeys: const {});
      final secureKeyValueStore = InMemorySecureKeyValueStore(
        declaredKeys: const {},
      );
      final navigator = FakeAppNavigator();
      final session = FakeSessionContext();
      final devicePermissions = FakeDevicePermissions();
      const appInfo = FakeAppInfo();

      // When
      final context = MicroAppContext(
        communication: communication,
        apiClient: apiClient,
        analytics: analytics,
        crashReporter: crashReporter,
        logger: logger,
        featureFlags: featureFlags,
        keyValueStore: keyValueStore,
        secureKeyValueStore: secureKeyValueStore,
        navigator: navigator,
        session: session,
        devicePermissions: devicePermissions,
        appInfo: appInfo,
      );

      // Then
      expect(context.communication, same(communication));
      expect(context.apiClient, same(apiClient));
      expect(context.analytics, same(analytics));
      expect(context.crashReporter, same(crashReporter));
      expect(context.logger, same(logger));
      expect(context.featureFlags, same(featureFlags));
      expect(context.keyValueStore, same(keyValueStore));
      expect(context.secureKeyValueStore, same(secureKeyValueStore));
      expect(context.navigator, same(navigator));
      expect(context.session, same(session));
      expect(context.devicePermissions, same(devicePermissions));
      expect(context.appInfo, same(appInfo));
    });
  });

  group('Given a context and an injector', () {
    late ReferenceInjector injector;
    late MicroAppContext context;

    setUp(() {
      injector = ReferenceInjector();
      context = _context();
    });

    tearDown(() => injector.reset());

    test(
      'When it registers in the injector under an id, '
      'Then the context and each capability resolve to the same instances',
      () {
        // Given: the context and the injector.

        // When
        context.registerIn(injector, instanceName: 'accounts');

        // Then
        expect(
          injector.get<MicroAppContext>(instanceName: 'accounts'),
          same(context),
        );
        expect(
          injector.get<InterModuleCommunication>(instanceName: 'accounts'),
          same(context.communication),
        );
        expect(
          injector.get<ApiClient>(instanceName: 'accounts'),
          same(context.apiClient),
        );
        expect(
          injector.get<Analytics>(instanceName: 'accounts'),
          same(context.analytics),
        );
        expect(
          injector.get<CrashReporter>(instanceName: 'accounts'),
          same(context.crashReporter),
        );
        expect(
          injector.get<AppLogger>(instanceName: 'accounts'),
          same(context.logger),
        );
        expect(
          injector.get<FeatureFlags>(instanceName: 'accounts'),
          same(context.featureFlags),
        );
        expect(
          injector.get<KeyValueStore>(instanceName: 'accounts'),
          same(context.keyValueStore),
        );
        expect(
          injector.get<SecureKeyValueStore>(instanceName: 'accounts'),
          same(context.secureKeyValueStore),
        );
        expect(
          injector.get<AppNavigator>(instanceName: 'accounts'),
          same(context.navigator),
        );
        expect(
          injector.get<SessionContext>(instanceName: 'accounts'),
          same(context.session),
        );
        expect(
          injector.get<DevicePermissions>(instanceName: 'accounts'),
          same(context.devicePermissions),
        );
        expect(
          injector.get<AppInfo>(instanceName: 'accounts'),
          same(context.appInfo),
        );
        expect(injector.get<ApiClient>(), isNull);
        expect(injector.get<ApiClient>(instanceName: 'transfers'), isNull);
      },
    );

    test('When it registers again without override, '
        'Then the first registration stays', () {
      // Given
      context.registerIn(injector, instanceName: 'accounts');
      final other = _context();

      // When
      other.registerIn(injector, instanceName: 'accounts');

      // Then
      expect(
        injector.get<MicroAppContext>(instanceName: 'accounts'),
        same(context),
      );
      expect(
        injector.get<ApiClient>(instanceName: 'accounts'),
        same(context.apiClient),
      );
    });

    test('When it registers again with override, '
        'Then every registration is replaced', () {
      // Given
      context.registerIn(injector, instanceName: 'accounts');
      final other = _context();

      // When
      other.registerIn(injector, instanceName: 'accounts', override: true);

      // Then
      expect(
        injector.get<MicroAppContext>(instanceName: 'accounts'),
        same(other),
      );
      expect(
        injector.get<ApiClient>(instanceName: 'accounts'),
        same(other.apiClient),
      );
    });
  });

  group('Given a context', () {
    test('When it is copied with one capability, '
        'Then only that capability changes', () {
      // Given
      final context = _context();
      final apiClient = RecordingApiClient();

      // When
      final copy = context.copyWith(apiClient: apiClient);

      // Then
      expect(copy, isNot(same(context)));
      expect(copy.apiClient, same(apiClient));
      expect(copy.communication, same(context.communication));
      expect(copy.analytics, same(context.analytics));
      expect(copy.crashReporter, same(context.crashReporter));
      expect(copy.logger, same(context.logger));
      expect(copy.featureFlags, same(context.featureFlags));
      expect(copy.keyValueStore, same(context.keyValueStore));
      expect(copy.secureKeyValueStore, same(context.secureKeyValueStore));
      expect(copy.navigator, same(context.navigator));
      expect(copy.session, same(context.session));
      expect(copy.devicePermissions, same(context.devicePermissions));
      expect(copy.appInfo, same(context.appInfo));
    });
  });
}
