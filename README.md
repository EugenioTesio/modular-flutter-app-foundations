# Foundations

Foundations holds the shared contracts of the modular Flutter app. It is the
only package a micro app depends on. With it, micro apps exchange data and UI
without importing each other, use platform capabilities without depending on
a vendor, and plug into any host the same way.

Foundations contains contracts, plus `ModularAppContainer`, which starts a
host's micro apps. Core implements the contracts and gives each micro app its
own instances through a `MicroAppContext`. There are no global instances, so a
test can replace any contract with a hand-written fake.

Foundations also delivers two first-party packages, re-exported unchanged:

- `design_system` **0.4.0**: tokens, themes, and accessible components, from
  its own repository,
  [`modular-flutter-app-design-system`](https://github.com/EugenioTesio/modular-flutter-app-design-system).
- `switchable_state` **0.2.0**: the state-management contract. The host
  chooses the adapter, which must be a 0.2 adapter.

These are the versions that Foundations 0.5.0 delivers. `CHANGELOG.md` states
which version of each package every release delivers.

## Entry points

| Import | For | Provides |
|--------|-----|----------|
| `package:foundations/foundations.dart` | Micro apps, Core, hosts | Every contract, plus the re-exported `design_system` and `switchable_state` |
| `package:foundations/testing.dart` | Test suites of Core and stubs | `InterModuleConformance`, which checks an `InterModuleCommunication` implementation |

Nothing under `lib/src/` can be imported directly.

## Adding the dependency

Depend on a release tag:

```yaml
dependencies:
  foundations:
    git:
      url: https://github.com/EugenioTesio/modular-flutter-app-foundations.git
      ref: v0.5.0
```

Do not add `design_system` or `switchable_state` yourself. Pub resolves them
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
      return const InterModuleCommunicationResponse.failure(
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
      case Err(failure: ApiException(statusCode: 404)):
        return const InterModuleCommunicationResponse.failure(
          statusCode: InterModuleStatusCode.notFound,
          errorCode: 'account_not_found',
        );
      case Err():
        return const InterModuleCommunicationResponse.failure(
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
  late final MicroAppContext _context;

  @override
  String get id => 'accounts';

  @override
  Future<void> initialize(MicroAppContext context) async => _context = context;

  @override
  List<DataEndpointProvider> get dataEndpoints => [
    AccountsBalanceProvider(apiClient: _context.apiClient),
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

Transfers gets `communication` from its own `MicroAppContext`.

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
2. Builds each micro app's context with your factory.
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

// On teardown: disposes in reverse order and returns any failures.
await container.dispose();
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
rethrown.

## Own the session

One micro app owns the login flow, such as `auth_microapp`. Only it can sign
the user in and out. Its class implements both `MicroApp` and
`AppSessionOwner`, and creates its stream of session events in its
constructor: an `AppSessionStarted` with the new `AppSession` after each
sign-in, and an `AppSessionEnded` with `AppSessionEndReason.signedOut` after
each sign-out.

The App Shell implements `AppSessionBroadcast` and pipes the owner's events
into it. It then passes both the owner and the broadcast to Core's bootstrap:

```dart
final sessions = ShellSessionBroadcast(); // extends AppSessionBroadcast
final auth = AuthMicroApp();
auth.sessionEvents.listen(sessions.broadcast);
```

Tokens flow only from the session owner, through the App Shell's session
broadcast, to Core, and from Core to the backend. Core keeps the session,
attaches the access token to every backend call, broadcasts an
`AppSessionRefreshed` after each refresh, and gives every micro app the
signed-in state and the user's identity through `SessionContext`. Neither the
broadcast nor the owner is part of `MicroAppContext`, so no other micro app
ever sees a token, signs in, or signs out.

```dart
final class AuthMicroApp implements MicroApp, AppSessionOwner {
  AuthMicroApp() : _events = StreamController.broadcast();

  final StreamController<AppSessionEvent> _events;
  late FreshApiClientFactory _freshClient;
  AppSession? _session;

  @override
  String get microAppId => 'auth';

  @override
  String get signInPath => '/auth/sign-in'; // requiresAuthentication: false

  @override
  Stream<AppSessionEvent> get sessionEvents => _events.stream;

  @override
  void attach(FreshApiClientFactory freshClient, AppSession? restored) {
    _freshClient = freshClient;
    _session = restored;
  }

  Future<void> signIn(String username, String password) async {
    final client = _freshClient(baseUrl: identityProvider);
    final result = await client.post(
      '/oauth/token',
      body: {'username': username, 'password': password},
    );
    if (result case Ok(:final value)) {
      final body = value.body! as Map<String, Object?>;
      final receivedAt = DateTime.now();
      _session = AppSession(
        identity: UserIdentity(userId: body['sub']! as String),
        accessToken: body['access_token']! as String,
        refreshToken: body['refresh_token']! as String,
        accessTokenExpiresAt: receivedAt.add(
          Duration(seconds: body['expires_in']! as int),
        ),
      );
      _events.add(AppSessionStarted(_session!));
    }
  }

  Future<void> signOut() async {
    final session = _session;
    if (session == null) return;
    _session = null;
    _events.add(const AppSessionEnded(AppSessionEndReason.signedOut));
    await _freshClient(baseUrl: identityProvider)
        .post('/oauth/revoke', body: {'token': session.refreshToken});
  }

  @override
  Future<Result<AppSession, AppSessionRefreshException>> refresh(
    AppSession session,
  ) async {/* a fresh client, then Ok, or Err with a rejected or failed refresh */}

  @override
  void onSessionEnded(AppSessionEndReason reason) {/* why Core ended it */}

  // id, routes, and the rest of MicroApp.
}
```

Follow these rules:

- **Announce, don't refresh on your own.** Emit `AppSessionStarted` after
  every sign-in, even while a session is held, and `AppSessionEnded` with
  `signedOut` after every sign-out. Never emit `AppSessionRefreshed`: Core
  asks for a refresh through `refresh` and broadcasts the result.
- **Compute each expiry at receipt.** An expiry is the time the token
  arrived plus its lifetime (`expires_in`), on the device's clock. Never read
  it from the JWT's `exp` claim, which uses the server's clock. Leave it
  `null` when the backend gives no lifetime.
- **Send every token call through its own fresh client**, from the factory
  Core passes to `attach`. That includes sign-in, refresh, and sign-out.
  Never use the micro app context's `apiClient` for them: it attaches the
  session's token and refreshes on HTTP 401.
- **Use an opaque, stable `UserIdentity.userId`**, never an email address or
  a phone number. Core sets it as the crash reporter's pseudonymous user
  identifier.

`refresh` returns `AppSessionRefreshRejectedException` when the refresh token
is no longer valid, which ends the session, or
`AppSessionRefreshFailedException` with the failure for anything else, which
keeps it. When Core ends a session itself, it broadcasts an `AppSessionEnded`
and calls `onSessionEnded` with the `AppSessionEndReason`. A test can pass a
fake fresh-client factory and an in-memory broadcast, so the auth micro app is
tested without Core.

## Inclusion rules

Every micro app, Core, and every host depends on Foundations, so its public
surface stays small. A change is rejected when it adds any of the following:

- **Feature models**, such as an account, card, or transfer response. They
  stay in the micro app that owns them and cross module boundaries as maps
  through inter-module communication.
- **Business entitlements.** The permissions contract covers only device
  permissions. Who may see or do what is decided by the micro app that owns
  the data.
- **Wrappers around `design_system` or `switchable_state`.** Both are
  re-exported unchanged, with no wrappers, renames, or `show`/`hide` lists.
- **A new capability.** The capability set is fixed: app info, API client,
  analytics, crash reporting, logging, feature flags, key-value storage
  (general and secure), navigation, session, and device permissions. Adding
  one needs a specification change first.
- **Implementations, vendor types, global state, or new runtime
  dependencies.** The one concrete class is `ModularAppContainer`, which
  implements no capability. The runtime dependencies are `flutter`,
  `design_system`, and `switchable_state`.

## Versioning and deprecation

- Foundations follows semantic versioning, and releases are git tags `vX.Y.Z`.
  Below 1.0.0 a breaking change bumps the minor version; from 1.0.0 on, it
  bumps the major version.
- Removing, renaming, or changing a public element in a way that breaks
  callers or implementers is a breaking change. Its changelog entry includes
  migration notes.
- Adopting a breaking `design_system` or `switchable_state` release makes the
  Foundations release breaking too.
- A public element is marked `@Deprecated`, naming its replacement, for at
  least one minor release before it is removed.
- An endpoint changes incompatibly under a new versioned address, such as
  `/cards/v2/home-banner`. The provider keeps serving the old address until
  its consumers have moved.
- Each `CHANGELOG.md` entry has Added, Changed, Deprecated, Removed, and
  Breaking sections. It also states the `design_system` and
  `switchable_state` versions the release delivers.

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
