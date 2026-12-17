# Foundations

Foundations holds the shared contracts of the modular Flutter app. It is the
only package a micro app depends on. With it, micro apps exchange data and UI
without importing each other, use platform capabilities without depending on
a vendor, and plug into any host the same way.

Foundations contains contracts, plus `ModularAppContainer`, which starts a
host's micro apps, and `Injector`, the one access point to dependencies.
Foundations implements none of its contracts: every implementation lives in
Core. Core implements the contracts, initializes its injector as `Injector.I`, and registers
each micro app's `MicroAppContext` and each of its capabilities under the
micro app's id. That injector is the only global, so a test initializes its own
and replaces any contract with a hand-written fake.

```dart
// Anywhere in the Accounts micro app; both are the same instance.
final analytics = Injector.I
    .get<MicroAppContext>(instanceName: AccountsMicroApp.microAppId)!
    .analytics;
final sameAnalytics =
    Injector.I.get<Analytics>(instanceName: AccountsMicroApp.microAppId)!;
```

Foundations also delivers three packages, re-exported unchanged:

- `design_system` **0.4.0**: tokens, themes, and accessible components, from
  its own repository,
  [`modular-flutter-app-design-system`](https://github.com/EugenioTesio/modular-flutter-app-design-system).
- `switchable_state` **0.2.0**: the state-management contract. The host
  chooses the adapter, which must be a 0.2 adapter.
- `equatable` **3.0.0**: value equality. The entities of a micro app's domain
  layer extend `Equatable` and list their fields in `props`, so they are
  immutable and compare by value. In debug builds `Equatable.toString` prints
  every prop, so an entity that holds a token, a password, or personal data
  overrides `toString`.

These are the versions that Foundations 0.7.0 delivers. `CHANGELOG.md` states
which version of each package every release delivers.

## Entry points

| Import | For | Provides |
|--------|-----|----------|
| `package:foundations/foundations.dart` | Micro apps, Core, hosts | Every contract, plus the re-exported `design_system`, `switchable_state`, and `equatable` |
| `package:foundations/testing.dart` | Test suites of Core and stubs | `InterModuleConformance`, which checks an `InterModuleCommunication` implementation |

Nothing under `lib/src/` can be imported directly.

## Adding the dependency

Depend on a release tag:

```yaml
dependencies:
  foundations:
    git:
      url: https://github.com/EugenioTesio/modular-flutter-app-foundations.git
      ref: v0.7.0
```

Do not add `design_system`, `switchable_state`, or `equatable` yourself. Pub resolves them
through Foundations, so every module uses the same versions.

## Guide: publish data in one micro app and use it in another

This guide connects two micro apps. Accounts publishes an account's balance at
`/accounts/v1/balance`, and Transfers reads it. Neither one imports the other.
Each depends only on Foundations.

### 1. Describe the endpoint in the providing micro app

Addresses follow `/<module>/v<N>/<name>`. The provider declares its required
parameters, and the contract enforces them for every caller.

```dart
// accounts/lib/src/balance_provider.dart
import 'package:foundations/foundations.dart';

final class AccountsBalanceProvider implements DataEndpointProvider {
  const AccountsBalanceProvider({required this.apiClient});

  final ApiClient apiClient;

  @override
  InterModuleEndpoint get endpoint => const InterModuleEndpoint(
    url: '/accounts/v1/balance',
    requiredParameters: {'accountId'},
  );

  @override
  Future<InterModuleCommunicationResponse<Map<String, Object?>>> handle(
    Map<String, Object?> parameters,
  ) async {
    final accountId = parameters['accountId'];
    if (accountId is! String || accountId.isEmpty) {
      return const InterModuleCommunicationResponse.error(
        statusCode: InterModuleStatusCode.badRequest,
        errorCode: 'invalid_account_id',
      );
    }
    switch (await apiClient.get('/accounts/$accountId/balance')) {
      case Ok(:final value):
        final body = value.body! as Map<String, Object?>;
        // Only primitives, lists, and maps cross module boundaries.
        return InterModuleCommunicationResponse.success({
          'accountId': accountId,
          'available': body['available'],
          'currency': body['currency'],
        });
      case Err(exception: ApiException(statusCode: 404)):
        return const InterModuleCommunicationResponse.error(
          statusCode: InterModuleStatusCode.notFound,
          errorCode: 'account_not_found',
        );
      case Err():
        return const InterModuleCommunicationResponse.error(
          statusCode: InterModuleStatusCode.internalError,
        );
    }
  }
}
```

### 2. Declare the provider in the micro app

The host registers every declared provider in one step after it initializes
the micro apps. A micro app never registers endpoints any other way.

```dart
// accounts/lib/accounts.dart
final class AccountsMicroApp implements MicroApp {
  static const microAppId = 'accounts';

  @override
  String get id => microAppId;

  @override
  Future<void> initialize() async {
    // Register the micro app's own types next to Core's capabilities.
    Injector.I.registerLazySingleton<AccountsRepository>(
      () => AccountsRepository(
        apiClient: Injector.I.get<ApiClient>(instanceName: microAppId)!,
      ),
    );
  }

  @override
  List<DataEndpointProvider> get dataEndpoints => [
    AccountsBalanceProvider(
      apiClient: Injector.I.get<ApiClient>(instanceName: microAppId)!,
    ),
  ];

  // storedKeys, routes, widgetEndpoints, localizationsDelegates, dispose …
}
```

### 3. Request the data from the consuming micro app

Transfers knows only the address and the shape of the map. It branches on the
status, and on the error code when it needs to.

```dart
// transfers/lib/src/source_account.dart
Future<String> describeSource(
  InterModuleCommunication communication,
  String accountId,
) async {
  final response = await communication.request(
    endpoint: InterModuleEndpoint(
      url: '/accounts/v1/balance',
      parameters: {'accountId': accountId},
      traceName: 'transfers.source_balance',
    ),
  );
  return switch ((response.statusCode, response.errorCode)) {
    (InterModuleStatusCode.ok, _) =>
      'Available: ${response.data!['available']} ${response.data!['currency']}',
    (InterModuleStatusCode.badRequest, InterModuleErrorCode.unauthenticated) =>
      'Sign in to continue.',
    (InterModuleStatusCode.badRequest, _) => 'Choose an account.',
    (InterModuleStatusCode.notFound, InterModuleErrorCode.endpointNotRegistered) =>
      'Accounts is not available in this application.',
    (InterModuleStatusCode.notFound, _) => 'The account was not found.',
    _ => 'Something went wrong. Please try again.',
  };
}
```

Transfers reads `communication` from `Injector.I` under its own id, either
on its own or from its `MicroAppContext`.

### 4. Handle every outcome

The statuses are application outcomes, not HTTP responses. There are exactly
four:

| Status | Meaning | Error code |
|--------|---------|------------|
| 200 | Success; `data` holds the map | none |
| 400 | The request was refused | `missing_required_parameters` (a required parameter is absent or `null`), `unauthenticated`, `forbidden`, or the provider's own code |
| 404 | Nothing answered | `endpoint_not_registered` (the providing micro app isn't installed), or the provider's own code |
| 500 | The provider failed | none, and no exception text reaches the caller |

`response.isSuccess` is true exactly for 200–299.

### 5. Test both sides without a host

- **Provider**: call `handle` directly with a fake `ApiClient`.
- **Consumer**: pass a hand-written fake `InterModuleCommunication` that
  returns each of the four outcomes.
- **Communication implementation** (Core or a stub): run
  `InterModuleConformance.cases` from `package:foundations/testing.dart`.

To share UI instead of data, follow the same steps with a
`WidgetEndpointProvider` and `getWidget`. The provider returns its widget
synchronously, and the widget loads its own data and shows its own loading and
error states.

The runnable example in [`example/`](example/) shows all of this with three
micro apps: Home, Transfers, and Cards.

```bash
cd example && flutter run
```

## Start micro apps in a host

`ModularAppContainer` runs the host sequence for the App Shell, a standalone
example, or any other host. It's the counterpart of `AppShellContainer` in
`flutter_enterprise_architecture`, without tenants or a route type parameter.

When you call `bootstrap`, the container:

1. Checks that micro app ids and stored keys are unique.
2. Builds each micro app's context with your factory, and registers it and
   each of its capabilities in `Injector.I` under the micro app's id.
3. Initializes the micro apps in list order.
4. Checks the route trees, yours and theirs, without changing them.
5. Registers every endpoint provider at once.

It builds no router. It hands you the routes and localization delegates
exactly as they were declared. Your app's own declarations go in a
`ModularAppHost`: its screens (paths start with `/` and stay outside every
micro app's `/<microAppId>`), localization delegates, stored keys, and
endpoints. They are checked with the micro apps' and listed first:

```dart
final container = ModularAppContainer(
  microApps: [HomeMicroApp(), AccountsMicroApp(), TransfersMicroApp()],
  host: ModularAppHost(
    routes: [
      MicroAppRoute(
        path: '/sign-in',
        builder: (context, parameters, body) => const SignInScreen(),
        requiresAuthentication: false,
      ),
    ],
    localizationsDelegates: [AppLocalizations.delegate],
    storedKeys: {'app.locale'},
    dataEndpoints: [AppVersionProvider(appInfo)], // /app/v1/version
  ),
);
// The host initializes an injector first; Core initializes one over get_it.
final instance = Injector.init(hostInjector);
await container.bootstrap(
  communication: communication,
  // Shared services, a crash reporter that adds the micro app's id, and
  // stores limited to its storedKeys.
  contextFor: (microApp) => MicroAppContext(/* … */),
);

final router = GoRouter(
  routes: [...container.routes.map(toGoRoute)],
  redirect: (context, state) =>
      container.requiresAuthentication(state.fullPath ?? '') == true &&
              session.current is Unauthenticated
          ? '/sign-in'
          : null,
);
runApp(MaterialApp.router(
  routerConfig: router,
  localizationsDelegates: container.localizationsDelegates,
));

// On teardown: disposes in reverse order and returns any exceptions, then
// empties Injector.I and removes the registrations.
await container.dispose();
instance.dispose();
await hostInjector.reset();
```

The container also offers these:

| Member | Use |
|--------|-----|
| `routesByMicroApp`, `localizationsDelegatesByMicroApp` | The micro apps' declarations, keyed by micro app id. |
| `microAppIdOf(fullPath)` | The micro app that owns a screen, for analytics or crash context; `null` for a host route. |
| `storedKeysByMicroApp`, `hostStoredKeys` | Storage housekeeping, such as wiping secure keys on sign-out. |
| `endpointsByMicroApp`, `hostEndpoints` | A diagnostics screen. |
| `contexts` | The context each micro app received. |

A wiring mistake throws a `ModularAppStartupException`. Its `type` says which
rule broke: a duplicate id, stored key, or route path, a malformed path, a
host route inside a micro app's paths, or a second `bootstrap`. Its message names
every culprit.

A micro app whose `initialize` fails is logged and reported, and the error is
rethrown. `bootstrap` without an initialized injector throws an
`InjectorNotInitializedException`, and initializing a second injector throws an
`InjectorAlreadyInitializedException`, so only one host runs per isolate.

## The session

Foundations defines only `SessionContext`, the read-only session every micro
app reads as `MicroAppContext.session`, or as `SessionContext` in
`Injector.I` under its id. Core implements it, but never owns
the session: it only delivers it.

The micro app that owns authentication, such as `auth_microapp`, signs the
user in and out, keeps the tokens, and publishes the session as a stream of
`SessionState`s. Its own types, such as the access token and the refresh
contract, live in that micro app, not in Foundations.

The host connects that stream to Core, which re-sends each change through
`SessionContext`. Until the first state arrives, the session is
`Unauthenticated`. The App Shell, and each micro app's example project that
needs sign-in, connect the auth micro app through `core_kit`, a package in
Core's repository that depends on Core and the auth micro app.

## API call interceptors

`ApiCallInterceptor` runs around every call sent through an `ApiClient`:
`onRequest` before the call is sent, and `onError` when it fails. Like a Dio
interceptor, each method decides through its handler what happens next:

- `ApiCallRequestHandler`: `next` to go on, `resolve` to answer without
  sending, or `reject` to stop the call.
- `ApiCallErrorHandler`: `next` to pass the exception on, `resolve`,
  `reject`, or `retry` to send the call again, once.

The host lists its interceptors, and Core runs them on every call of every
micro app, in that order. A micro app that offers one implements it: the auth
micro app's interceptor sets the access token on each call, and on a `401`
renews it and asks for a retry. Hosts list it last, so its `Authorization`
header wins.

```dart
final class DeviceIdInterceptor implements ApiCallInterceptor {
  const DeviceIdInterceptor(this.deviceId);

  final String deviceId;

  @override
  Future<void> onRequest(ApiCall call, ApiCallRequestHandler handler) async {
    call.headers['X-Device-Id'] = deviceId;
    handler.next(call);
  }

  @override
  Future<void> onError(
    ApiCall call,
    ApiException exception,
    ApiCallErrorHandler handler,
  ) async {
    handler.next(exception);
  }
}
```

## Inclusion rules

Every micro app, Core, and every host depends on Foundations, so its public
surface stays small. A change is rejected when it adds any of the following:

- **Feature models**, such as an account, card, or transfer response. They
  stay in the micro app that owns them and cross module boundaries as maps
  through inter-module communication.
- **Business entitlements.** The permissions contract covers only device
  permissions. Who may see or do what is decided by the micro app that owns
  the data.
- **Wrappers around `design_system`, `switchable_state`, or `equatable`.**
  All three are re-exported unchanged, with no wrappers, renames, or
  `show`/`hide` lists.
- **A new capability.** The capability set is fixed: app info, API client,
  analytics, crash reporting, logging, feature flags, key-value storage
  (general and secure), navigation, session, and device permissions. Adding
  one needs a specification change first.
- **Implementations, vendor types, global state, or new runtime
  dependencies.** Every implementation of a contract lives in Core, including
  the injector, `InjectorImpl`. Foundations' concrete classes are value types,
  exceptions, `ModularAppContainer`, and the `Injector` access point, and none
  of them implements a contract (`test/architecture/no_implementations_test.dart`).
  The one global is the injector a host initializes as `Injector.I`. The runtime dependencies are
  `flutter`, `design_system`, `switchable_state`, and `equatable`.

## Versioning and deprecation

- Foundations follows semantic versioning, and releases are git tags `vX.Y.Z`.
  Below 1.0.0 a breaking change bumps the minor version; from 1.0.0 on, it
  bumps the major version.
- Removing, renaming, or changing a public element in a way that breaks
  callers or implementers is a breaking change. Its changelog entry includes
  migration notes.
- Adopting a breaking `design_system`, `switchable_state`, or `equatable`
  release makes the Foundations release breaking too.
- A public element is marked `@Deprecated`, naming its replacement, for at
  least one minor release before it is removed.
- An endpoint changes incompatibly under a new versioned address, such as
  `/cards/v2/home-banner`. The provider keeps serving the old address until
  its consumers have moved.
- Each `CHANGELOG.md` entry has Added, Changed, Deprecated, Removed, and
  Breaking sections. It also states the `design_system`,
  `switchable_state`, and `equatable` versions the release delivers.

The pull request template walks through these checks.

## Developing against a local Design System checkout

`design_system` lives in its own repository,
[`modular-flutter-app-design-system`](https://github.com/EugenioTesio/modular-flutter-app-design-system).
`pubspec.yaml` pins one release through its git tag:

```yaml
design_system:
  git:
    url: https://github.com/EugenioTesio/modular-flutter-app-design-system.git
    ref: v0.1.1
```

To try an unreleased Design System change in Foundations, check out both
repositories side by side (the container repository does this with its
`design-system` and `foundations` submodules) and add a `pubspec_overrides.yaml`
next to this `pubspec.yaml`:

```yaml
dependency_overrides:
  design_system:
    path: ../design-system
```

The file is git-ignored and is never committed. Delete it, and run
`flutter pub get`, to go back to the pinned release. A Design System change
reaches consumers only after it is released with a new tag and Foundations
pins that tag.

## Development

| Check | Command |
|-------|---------|
| Analyze (0 issues) | `flutter analyze` |
| Tests | `flutter test` |
| API docs (0 warnings) | `dart doc --dry-run` |
| Coverage (at least 90% of `lib/`) | `flutter test --coverage`, which writes `coverage/lcov.info` |
| Git consumer resolution | `tool/git_consumer_smoke.sh` |

There is no CI. Run these before opening a pull request, in this package and
the example.
