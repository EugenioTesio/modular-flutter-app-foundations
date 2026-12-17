/// Library of the shared contracts of the modular Flutter app: the only
/// package a micro app depends on.
///
/// Use this as the single Foundations import in micro apps, Core, and hosts.
/// It provides:
///
/// * **Inter-module communication**: [InterModuleCommunication], with
///   [DataEndpointProvider] and [WidgetEndpointProvider], so micro apps
///   exchange data and UI without importing each other.
/// * **Capabilities**, written in the application's own vocabulary so no
///   micro app depends on a vendor: [AppInfo], [ApiClient], [Analytics],
///   [CrashReporter], [AppLogger], [FeatureFlags], [KeyValueStore] and
///   [SecureKeyValueStore], [AppNavigator], [SessionContext], and
///   [DevicePermissions].
/// * **API call interceptors**: [ApiCallInterceptor], which runs around every
///   call of every [ApiClient], before it is sent and when it fails, and
///   decides through an [ApiCallRequestHandler] or an [ApiCallErrorHandler]
///   what happens next, the way a Dio interceptor does. The host lists them;
///   a micro app that offers one, such as the auth micro app, implements it.
/// * **Micro app integration**: [MicroApp], [MicroAppContext], and the
///   router-neutral route tree ([MicroAppRoute] and [MicroAppRouteGroup]),
///   so any host integrates any micro app the same way, and
///   [ModularAppContainer], which runs that integration for a host, with
///   the host's own declarations in a [ModularAppHost].
/// * **Dependency injection**: [InjectorAbstraction], reached as
///   `Injector.I` through the [Injector] access point, where each micro app finds its
///   [MicroAppContext] and capabilities under its id and registers its own
///   types.
/// * **Outcomes and exceptions**: [Result] with [Ok] and [Err], and the
///   exceptions [ApiException], [StorageException], [NavigationException],
///   [DuplicateEndpointException], [ModularAppStartupException],
///   [InjectorNotInitializedException], and
///   [InjectorAlreadyInitializedException].
/// * **The unified design system**, re-exported unchanged, with multi-brand
///   theming:
///   * Brands are data. [DsW3cBrandParser] reads a [DsBrand] from a brand
///     file in the W3C Design Tokens format, other formats extend
///     [DsBrandParser], and [DsContrastGate] reports any color pair of a
///     brand that is too low in contrast.
///   * The App Shell brands the whole app with [DsTheme.light] and
///     [DsTheme.dark]. A micro app brands its own screens with
///     [DsBrandScope], and the nearest brand wins.
///   * Screens read tokens from the nearest brand, such as
///     [DsThemeContext.dsSpacing] and [DsThemeContext.dsColors], and space
///     children with [DsGap].
///   * Components such as [DsPageScaffold], [DsButton], and [DsTextField]
///     follow the nearest brand.
/// * **The state-management contract** `switchable_state`, re-exported
///   unchanged: declare state with [AppState], read it below a [StateScope],
///   and keep screen state with [StateStoreOwner]. The host picks the
///   [StateAdapter]; micro apps never construct one.
/// * **Value equality** with `equatable`, re-exported unchanged: the entities
///   of a micro app's domain layer extend [Equatable] and list their fields in
///   [Equatable.props], so they are immutable and compare by value. In debug
///   builds, [Equatable]'s `toString` prints every prop, so a type that holds
///   a token, a password, or personal data overrides `toString`.
///
/// This is **not** an implementation: every contract is an interface that
/// Core implements, and [Injector] only holds the injector Core initializes.
///
/// Built-in: Core initializes its injector as `Injector.I` and registers each
/// micro app's context and capabilities under the micro app's id. That
/// injector is the only global; tests initialize their own with
/// [Injector.init] and replace any contract with a hand-written
/// fake.
///
/// Usage from a micro app:
/// ```dart
/// import 'package:foundations/foundations.dart';
///
/// final class AccountsOverview {
///   AccountsOverview({required this.apiClient, required this.logger});
///
///   final ApiClient apiClient;
///   final AppLogger logger;
///
///   Future<List<Object?>> load() async {
///     switch (await apiClient.get('/accounts')) {
///       case Ok(:final value):
///         return value.body! as List<Object?>;
///       case Err(:final exception):
///         logger.warning('Accounts unavailable', error: exception);
///         return const [];
///     }
///   }
/// }
/// ```
///
/// Testing support for Core (the inter-module conformance check) lives in
/// `package:foundations/testing.dart`.
///
/// @docImport 'package:design_system/design_system.dart';
/// @docImport 'package:equatable/equatable.dart';
/// @docImport 'package:switchable_state/switchable_state.dart';
/// @docImport 'src/capabilities/analytics.dart';
/// @docImport 'src/capabilities/api_call_interceptor.dart';
/// @docImport 'src/capabilities/api_client.dart';
/// @docImport 'src/capabilities/app_info.dart';
/// @docImport 'src/capabilities/app_logger.dart';
/// @docImport 'src/capabilities/crash_reporter.dart';
/// @docImport 'src/capabilities/device_permissions.dart';
/// @docImport 'src/capabilities/feature_flags.dart';
/// @docImport 'src/capabilities/key_value_store.dart';
/// @docImport 'src/capabilities/session_context.dart';
/// @docImport 'src/common/result.dart';
/// @docImport 'src/exceptions/api_exception.dart';
/// @docImport 'src/exceptions/duplicate_endpoint_exception.dart';
/// @docImport 'src/exceptions/injector_already_initialized_exception.dart';
/// @docImport 'src/exceptions/injector_not_initialized_exception.dart';
/// @docImport 'src/injection/injector.dart';
/// @docImport 'src/injection/injector_abstraction.dart';
/// @docImport 'src/exceptions/modular_app_startup_exception.dart';
/// @docImport 'src/exceptions/navigation_exception.dart';
/// @docImport 'src/exceptions/storage_exception.dart';
/// @docImport 'src/inter_module/endpoint_provider.dart';
/// @docImport 'src/inter_module/inter_module_communication.dart';
/// @docImport 'src/inter_module/inter_module_endpoint.dart';
/// @docImport 'src/inter_module/inter_module_response.dart';
/// @docImport 'src/inter_module/inter_module_status.dart';
/// @docImport 'src/inter_module/inter_module_validator.dart';
/// @docImport 'src/micro_app/micro_app.dart';
/// @docImport 'src/micro_app/micro_app_context.dart';
/// @docImport 'src/micro_app/modular_app_container.dart';
/// @docImport 'src/micro_app/modular_app_host.dart';
/// @docImport 'src/routing/app_navigator.dart';
/// @docImport 'src/routing/micro_app_route.dart';
library;

// Delivered packages, re-exported unchanged: no show, hide, or renames.
export 'package:design_system/design_system.dart';
export 'package:equatable/equatable.dart';
export 'package:switchable_state/switchable_state.dart';

export 'src/capabilities/analytics.dart';
export 'src/capabilities/api_call_interceptor.dart';
export 'src/capabilities/api_client.dart';
export 'src/capabilities/app_info.dart';
export 'src/capabilities/app_logger.dart';
export 'src/capabilities/crash_reporter.dart';
export 'src/capabilities/device_permissions.dart';
export 'src/capabilities/feature_flags.dart';
export 'src/capabilities/key_value_store.dart';
export 'src/capabilities/session_context.dart';
export 'src/common/result.dart';
export 'src/exceptions/api_exception.dart';
export 'src/exceptions/duplicate_endpoint_exception.dart';
export 'src/exceptions/injector_already_initialized_exception.dart';
export 'src/exceptions/injector_not_initialized_exception.dart';
export 'src/exceptions/modular_app_startup_exception.dart';
export 'src/exceptions/navigation_exception.dart';
export 'src/exceptions/storage_exception.dart';
export 'src/injection/injector.dart';
export 'src/injection/injector_abstraction.dart';
export 'src/inter_module/endpoint_provider.dart';
export 'src/inter_module/inter_module_communication.dart';
export 'src/inter_module/inter_module_endpoint.dart';
export 'src/inter_module/inter_module_response.dart';
export 'src/inter_module/inter_module_status.dart';
export 'src/inter_module/inter_module_validator.dart';
export 'src/micro_app/micro_app.dart';
export 'src/micro_app/micro_app_context.dart';
export 'src/micro_app/modular_app_container.dart';
export 'src/micro_app/modular_app_host.dart';
export 'src/routing/app_navigator.dart';
export 'src/routing/micro_app_route.dart';
