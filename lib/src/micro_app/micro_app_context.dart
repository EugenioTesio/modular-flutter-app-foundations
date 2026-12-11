/// @docImport '../common/result.dart';
/// @docImport '../exceptions/storage_exception.dart';
/// @docImport '../injection/injector.dart';
/// @docImport 'micro_app.dart';
library;

import 'package:flutter/foundation.dart';

import '../capabilities/analytics.dart';
import '../capabilities/api_client.dart';
import '../capabilities/app_info.dart';
import '../capabilities/app_logger.dart';
import '../capabilities/crash_reporter.dart';
import '../capabilities/device_permissions.dart';
import '../capabilities/feature_flags.dart';
import '../capabilities/key_value_store.dart';
import '../capabilities/session_context.dart';
import '../injection/injector_abstraction.dart';
import '../inter_module/inter_module_communication.dart';
import '../routing/app_navigator.dart';

/// Bundle of every contract given to one micro app.
///
/// Use this to reach the micro app's capabilities from anywhere in the micro
/// app, through `Injector.I` with the micro app's [MicroApp.id] as the
/// instance name. Each capability is also registered on its own under the
/// same name, and both lookups return the same instance.
///
/// This is **not** shared between micro apps: each micro app has its own
/// context, registered under its own id.
///
/// Built-in: Core builds one context per micro app, and the host registers
/// it with [registerIn] before [MicroApp.initialize]. Most fields are
/// instances shared by every micro app, but [crashReporter] adds that micro
/// app's [MicroApp.id] to its reports, and [keyValueStore] and
/// [secureKeyValueStore] are limited to the keys it declares in
/// [MicroApp.storedKeys], so micro apps can't overwrite each other's values.
///
/// Rules:
/// * Every field is required, so a host that forgets a contract fails to
///   compile.
/// * Equality is identity: a context is a bundle of services, not a value.
/// * In the App Shell, a micro app can't override or unregister its context
///   or its capabilities; the call has no effect. A standalone example may.
///
/// Usage from a micro app:
/// ```dart
/// @override
/// Future<void> initialize() async {
///   final context = Injector.I.get<MicroAppContext>(
///     instanceName: AccountsMicroApp.microAppId,
///   )!;
///   _sessionChanges = context.session.changes.listen(_onSessionChanged);
/// }
///
/// // Anywhere else in the micro app, the same instance either way:
/// final analytics = Injector.I
///     .get<MicroAppContext>(instanceName: AccountsMicroApp.microAppId)!
///     .analytics;
/// final sameAnalytics = Injector.I.get<Analytics>(
///   instanceName: AccountsMicroApp.microAppId,
/// )!;
/// ```
@immutable
final class MicroAppContext {
  /// Creates a micro app context.
  ///
  /// Parameters:
  /// * [communication] - Inter-module communication, shared by every module.
  /// * [apiClient] - The backend client.
  /// * [analytics] - Product analytics.
  /// * [crashReporter] - Crash and error reporting.
  /// * [logger] - Diagnostic logging.
  /// * [featureFlags] - Remote feature flags.
  /// * [keyValueStore] - General storage, limited to the micro app's
  ///   declared keys.
  /// * [secureKeyValueStore] - Secure storage, limited to the micro app's
  ///   declared keys.
  /// * [navigator] - Navigation between screens.
  /// * [session] - The signed-in user, if any.
  /// * [devicePermissions] - Operating-system permissions.
  /// * [appInfo] - Facts about the running application.
  const MicroAppContext({
    required this.communication,
    required this.apiClient,
    required this.analytics,
    required this.crashReporter,
    required this.logger,
    required this.featureFlags,
    required this.keyValueStore,
    required this.secureKeyValueStore,
    required this.navigator,
    required this.session,
    required this.devicePermissions,
    required this.appInfo,
  });

  /// Inter-module communication, used to request data and UI from other
  /// modules.
  final InterModuleCommunication communication;

  /// Client that is the micro app's only path to the backend.
  final ApiClient apiClient;

  /// Product analytics for events and screen views.
  final Analytics analytics;

  /// Crash reporter for errors the micro app handles or can't recover from.
  final CrashReporter crashReporter;

  /// Logger for diagnostic entries.
  final AppLogger logger;

  /// Feature flags, with change notifications.
  final FeatureFlags featureFlags;

  /// General storage, limited to the micro app's declared keys.
  ///
  /// Any operation on another key returns an [Err] holding a
  /// [StorageException] of type [StorageExceptionType.undeclaredKey].
  final KeyValueStore keyValueStore;

  /// Secure storage, limited to the micro app's declared keys, in the same
  /// way as [keyValueStore].
  final SecureKeyValueStore secureKeyValueStore;

  /// Navigator for opening screens by location, including other micro apps'.
  final AppNavigator navigator;

  /// Session that tells whether a user is signed in, with change
  /// notifications.
  final SessionContext session;

  /// Device permissions, for checking and requesting operating-system
  /// permissions.
  final DevicePermissions devicePermissions;

  /// Facts about the running application, such as its version.
  final AppInfo appInfo;

  /// Registers this context and each of its 12 capabilities in [injector].
  ///
  /// Parameters:
  /// * [injector] - The injector to register in, usually `Injector.I`.
  /// * [instanceName] - The micro app's [MicroApp.id].
  /// * [override] - Whether to replace registrations that already exist;
  ///   defaults to `false`, which leaves them as they are.
  ///
  /// Registers [MicroAppContext], [InterModuleCommunication], [ApiClient],
  /// [Analytics], [CrashReporter], [AppLogger], [FeatureFlags],
  /// [KeyValueStore], [SecureKeyValueStore], [AppNavigator],
  /// [SessionContext], [DevicePermissions], and [AppInfo] as singletons
  /// under [instanceName]. Whether an override takes effect is the
  /// injector's decision: Core's ignores it in the App Shell.
  void registerIn(
    InjectorAbstraction injector, {
    required String instanceName,
    bool override = false,
  }) {
    injector
      ..registerSingleton<MicroAppContext>(
        this,
        instanceName: instanceName,
        override: override,
      )
      ..registerSingleton<InterModuleCommunication>(
        communication,
        instanceName: instanceName,
        override: override,
      )
      ..registerSingleton<ApiClient>(
        apiClient,
        instanceName: instanceName,
        override: override,
      )
      ..registerSingleton<Analytics>(
        analytics,
        instanceName: instanceName,
        override: override,
      )
      ..registerSingleton<CrashReporter>(
        crashReporter,
        instanceName: instanceName,
        override: override,
      )
      ..registerSingleton<AppLogger>(
        logger,
        instanceName: instanceName,
        override: override,
      )
      ..registerSingleton<FeatureFlags>(
        featureFlags,
        instanceName: instanceName,
        override: override,
      )
      ..registerSingleton<KeyValueStore>(
        keyValueStore,
        instanceName: instanceName,
        override: override,
      )
      ..registerSingleton<SecureKeyValueStore>(
        secureKeyValueStore,
        instanceName: instanceName,
        override: override,
      )
      ..registerSingleton<AppNavigator>(
        navigator,
        instanceName: instanceName,
        override: override,
      )
      ..registerSingleton<SessionContext>(
        session,
        instanceName: instanceName,
        override: override,
      )
      ..registerSingleton<DevicePermissions>(
        devicePermissions,
        instanceName: instanceName,
        override: override,
      )
      ..registerSingleton<AppInfo>(
        appInfo,
        instanceName: instanceName,
        override: override,
      );
  }

  /// Returns a copy of this context with the given capabilities replaced.
  ///
  /// Parameters:
  /// * [communication] - Optional replacement for [MicroAppContext.communication].
  /// * [apiClient] - Optional replacement for [MicroAppContext.apiClient].
  /// * [analytics] - Optional replacement for [MicroAppContext.analytics].
  /// * [crashReporter] - Optional replacement for
  ///   [MicroAppContext.crashReporter].
  /// * [logger] - Optional replacement for [MicroAppContext.logger].
  /// * [featureFlags] - Optional replacement for
  ///   [MicroAppContext.featureFlags].
  /// * [keyValueStore] - Optional replacement for
  ///   [MicroAppContext.keyValueStore].
  /// * [secureKeyValueStore] - Optional replacement for
  ///   [MicroAppContext.secureKeyValueStore].
  /// * [navigator] - Optional replacement for [MicroAppContext.navigator].
  /// * [session] - Optional replacement for [MicroAppContext.session].
  /// * [devicePermissions] - Optional replacement for
  ///   [MicroAppContext.devicePermissions].
  /// * [appInfo] - Optional replacement for [MicroAppContext.appInfo].
  ///
  /// Every capability left out keeps this context's instance.
  MicroAppContext copyWith({
    InterModuleCommunication? communication,
    ApiClient? apiClient,
    Analytics? analytics,
    CrashReporter? crashReporter,
    AppLogger? logger,
    FeatureFlags? featureFlags,
    KeyValueStore? keyValueStore,
    SecureKeyValueStore? secureKeyValueStore,
    AppNavigator? navigator,
    SessionContext? session,
    DevicePermissions? devicePermissions,
    AppInfo? appInfo,
  }) => MicroAppContext(
    communication: communication ?? this.communication,
    apiClient: apiClient ?? this.apiClient,
    analytics: analytics ?? this.analytics,
    crashReporter: crashReporter ?? this.crashReporter,
    logger: logger ?? this.logger,
    featureFlags: featureFlags ?? this.featureFlags,
    keyValueStore: keyValueStore ?? this.keyValueStore,
    secureKeyValueStore: secureKeyValueStore ?? this.secureKeyValueStore,
    navigator: navigator ?? this.navigator,
    session: session ?? this.session,
    devicePermissions: devicePermissions ?? this.devicePermissions,
    appInfo: appInfo ?? this.appInfo,
  );
}
