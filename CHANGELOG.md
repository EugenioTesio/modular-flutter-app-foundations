# Changelog

All notable changes to Foundations. The package follows
[semantic versioning](https://semver.org): below 1.0.0, a breaking change
bumps the minor version. Releases are git tags `vX.Y.Z`.

Each entry has the same sections, even when one is empty, and states the
versions of the two packages it delivers. Adopting a breaking change in either
of them makes the Foundations release breaking too.

## 0.7.1

Delivers design_system 0.4.1, which keeps a page's primary action above the
on-screen keyboard. The contracts don't change. Compatible with 0.7.0.

**Delivers**

- `design_system` **0.4.1**, pinned by the git tag `v0.4.1` of
  [`modular-flutter-app-design-system`](https://github.com/EugenioTesio/modular-flutter-app-design-system).
  Its
  [changelog](https://github.com/EugenioTesio/modular-flutter-app-design-system/blob/v0.4.1/CHANGELOG.md)
  has the details.
- `switchable_state` **0.2.0**, pinned exactly, unchanged.
- `equatable` **3.0.0**, pinned exactly, unchanged.

All three are re-exported unchanged from `package:foundations/foundations.dart`.

### Added

None.

### Changed

- `DsPageScaffold.primaryAction` sits right above the keyboard while it is
  open, instead of behind it.

### Deprecated

None.

### Removed

None.

### Breaking

None.

## 0.7.0

Adds `ApiCallInterceptor`, the contract that runs around every backend call:
before it is sent, and when it fails. Like a Dio interceptor, it decides
through a handler what happens next.

**Delivers**

- `design_system` **0.4.0**, pinned by the git tag `v0.4.0` of
  [`modular-flutter-app-design-system`](https://github.com/EugenioTesio/modular-flutter-app-design-system),
  unchanged.
- `switchable_state` **0.2.0**, pinned exactly, unchanged.
- `equatable` **3.0.0**, pinned exactly, unchanged.

All three are re-exported unchanged from `package:foundations/foundations.dart`.

### Added

- `ApiCallInterceptor`, with `onRequest(call, handler)` and
  `onError(call, exception, handler)`. A host lists interceptors in its
  configuration, and Core runs them on every call of every micro app. A micro
  app that offers one, such as the auth micro app, implements it.
- `ApiCallRequestHandler`, with `next`, `resolve`, and `reject`, and
  `ApiCallErrorHandler`, which adds `retry` and sends a failed call again,
  once. Core implements both.
- `ApiCall`, the call an interceptor sees: method, resolved address, owner,
  `isRetry`, and headers whose names compare without case. It replaces
  Core's `CoreApiCall`.

### Changed

- The docs of `ApiRequest` and `ApiClient` say that an `ApiCallInterceptor`
  the host lists attaches credentials.

### Deprecated

None.

### Removed

None.

### Breaking

None.

## 0.6.0

Delivers `equatable`, so the entities of every micro app's domain layer
extend `Equatable` and compare by value. Nothing else changes.

**Delivers**

- `design_system` **0.4.0**, pinned by the git tag `v0.4.0` of
  [`modular-flutter-app-design-system`](https://github.com/EugenioTesio/modular-flutter-app-design-system),
  unchanged.
- `switchable_state` **0.2.0**, pinned exactly, unchanged.
- `equatable` **3.0.0**, pinned exactly. New in this release.

All three are re-exported unchanged from `package:foundations/foundations.dart`.

### Added

- `equatable` 3.0.0 is a runtime dependency and is re-exported, so
  `Equatable` and `EquatableConfig` come with the single Foundations import.
  A micro app's entities extend `Equatable` and list their fields in `props`.
  In debug builds `Equatable.toString` prints every prop, so an entity that
  holds a token, a password, or personal data overrides `toString`.

### Changed

None.

### Deprecated

None.

### Removed

None.

### Breaking

None for Foundations' own API. A module that already depends on another
`equatable` version must move to 3.0.0, or drop its own dependency and use
the re-export.

## 0.5.0

**Breaking.** Renames the error-related names that said "failure", adds the
injector that micro apps reach as `Injector.I` (so `MicroApp.initialize`
takes no parameters), and delivers switchable_state 0.2.0 (breaking for
adapter authors). See Breaking below.

**Delivers**

- `design_system` **0.4.0**, pinned by the git tag `v0.4.0` of
  [`modular-flutter-app-design-system`](https://github.com/EugenioTesio/modular-flutter-app-design-system),
  unchanged.
- `switchable_state` **0.2.0**, pinned exactly. Its changelog lists what
  changed: `StateStore` gains `isClosed` and `listen`, type parameters may be
  nullable, `replace` ignores a snapshot equal to the current one, and it
  adds `StateListener`, `asListenable()`, `StateObserver`, `StateFamily`,
  `StateRegistry.reset`, `StateScope.maybeOf`, and `StateScope.inherit`.

Both are re-exported unchanged from `package:foundations/foundations.dart`.

### Added

- Dependency injection: `InjectorAbstraction`, with `FactoryFunc`,
  `FactoryFuncAsync`, and `DisposingFunc`, and `Injector`, the access point
  whose `Injector.I` reaches the injector the host initialized with
  `Injector.init`. `Injector` implements nothing; Core holds the
  implementation. The returned `InjectorInstance` empties `Injector.I` again
  with `dispose`.
  Reading `Injector.I` with none initialized throws an
  `InjectorNotInitializedException`; initializing a second throws an
  `InjectorAlreadyInitializedException`. Foundations still has no get_it
  dependency: Core implements the injector over get_it.
- `MicroAppContext.registerIn` registers a context and each of its 12
  capabilities under a micro app's id, and `MicroAppContext.copyWith`
  replaces some of them. `ModularAppContainer.bootstrap` registers every
  micro app's context this way before its `initialize`, so a micro app reads
  `Injector.I.get<MicroAppContext>(instanceName: id)!.analytics` or
  `Injector.I.get<Analytics>(instanceName: id)!`, the same instance.
- The documentation of `SessionContext` states how the session reaches
  micro apps. The micro app that owns authentication keeps the tokens and
  publishes the session as a stream, the host connects that stream to Core,
  and Core implements `SessionContext` and delivers it to every micro app.
  The README's "The session" section explains it.

### Changed

- `switchable_state` moves from 0.1.0 to 0.2.0. The development adapters and
  the example's adapter move to `^0.2.0`.

- Error-related names say "exception" or "error", never "failure":
  - `Err.failure` is now `Err.exception`, and the type parameters of
    `Result`, `Ok`, and `Err` are `<T, E>`.
  - `InterModuleCommunicationResponse.failure` is now
    `InterModuleCommunicationResponse.error`.
  - `StorageExceptionType.readFailed`, `writeFailed`, and `deleteFailed` are
    now `unreadable`, `unwritable`, and `undeletable`.

- `MicroApp.initialize()` takes no parameters. A micro app reads its context
  and capabilities from `Injector.I` under its id.
- `ModularAppContainer.bootstrap` needs an initialized injector.

### Deprecated

None.

### Removed

None.

### Breaking

- These changes reach hosts and adapter authors through
  `package:foundations/foundations.dart`. Follow switchable_state's
  migration notes:
  - Hosts move to 0.2 adapters, such as `switchable_state_riverpod` or
    `switchable_state_bloc` `^0.2.0`. A 0.1 adapter no longer resolves.
  - A custom adapter implements `isClosed` and `listen` on its stores, and
    passes the `switchable_state_test` 0.2.0 suite.
  - Writing a snapshot equal to the current one no longer notifies watchers,
    the first write included. A micro app that relied on that rebuild must
    write a different snapshot.
- Micro apps, providers, and hosts rename what they use:
  - `Err(:final failure)` and `Err(failure: …)` patterns, and reads of
    `.failure`, become `exception`.
  - `InterModuleCommunicationResponse.failure(…)` becomes
    `InterModuleCommunicationResponse.error(…)`, with the same parameters.
  - `StorageExceptionType.readFailed`, `writeFailed`, and `deleteFailed`
    become `unreadable`, `unwritable`, and `undeletable`.
- Micro apps read their context from the injector:
  - `Future<void> initialize(MicroAppContext context)` becomes
    `Future<void> initialize()`.
  - Where the micro app kept the context, read it with
    `Injector.I.get<MicroAppContext>(instanceName: id)!`, or read one
    capability with `Injector.I.get<ApiClient>(instanceName: id)!`.
  - Register the micro app's own types in `Injector.I` instead of building
    them only in fields; constructor overrides of those types still work.
- Hosts initialize an injector with `Injector.init` before
  `ModularAppContainer.bootstrap`, and dispose it with the returned
  `InjectorInstance` and a `reset` when they tear down. Core does this
  itself. Tests that bootstrap a container initialize one per test.

## 0.4.0

**Breaking.** Delivers design_system 0.4.0 (breaking: see its Migration
notes).

**Delivers**

- `design_system` **0.4.0**, clearer names, shared component styles, and
  token steps in component APIs, pinned by the git tag `v0.4.0` of
  [`modular-flutter-app-design-system`](https://github.com/EugenioTesio/modular-flutter-app-design-system).
  It is a breaking release: its
  [changelog](https://github.com/EugenioTesio/modular-flutter-app-design-system/blob/v0.4.0/CHANGELOG.md)
  lists what changed, and its **Migration** section shows the before and
  after code for each change. Brand files are unchanged (schema version 1).
- `switchable_state` **0.1.0**, pinned exactly, unchanged.

Both are re-exported unchanged from `package:foundations/foundations.dart`.

### Added

- Through the design system: `DsColors.fromBrand`, `DsTokens.fromBrand`,
  and `DsTheme.fromBrand`; `DsColors[role]`; `DsSpacing.onlyDirectional`;
  `copyWith` on `DsBrand` and its parts; a `DsButton` as the `action` of
  `DsInlineMessage` and `DsEmptyState`; and new `DsTextField` parameters
  (`focusNode`, `autofillHints`, `inputFormatters`, `maxLength`,
  `textCapitalization`, `autocorrect`, `enableSuggestions`).

### Changed

- The example uses `DsFeedbackTone` in place of `DsMessageTone`, and gives
  `DsLoadingIndicator` an icon-size step (`DsIconSizeStep.sm`) in place of a
  number.

### Deprecated

None in Foundations itself. The design system deprecates, for removal in
0.5.0: `DsMessageTone` (use `DsFeedbackTone`), `DsStatusScale` (use
`DsFeedbackScale`), `DsOpacities` (use `DsStateOpacities`),
`DsTokens.resolve` and `DsTheme.forBrightness` (use `fromBrand`),
`DsColors.role` (use `DsColors[role]`), `DsTextField.hint` (use
`hintText`), and `actionLabel` and `onAction` on `DsInlineMessage` and
`DsEmptyState` (use `action`).

### Removed

None.

### Breaking

- These changes reach micro apps through
  `package:foundations/foundations.dart`. Follow the design system's
  Migration notes:
  - `DsCard.padding` takes a `DsSpacingStep` (default `md`) in place of
    `EdgeInsetsGeometry`.
  - `DsLoadingIndicator.size` takes a `DsIconSizeStep` (default `md`) in
    place of a number.
  - The lint `ds_avoid_literal_spacing` no longer reports corner radii; the
    new `ds_avoid_literal_radius` does. Rename it in any `diagnostics:`
    setting that names it for radii.
  - The contrast gate checks more pairs, so a custom brand that passed
    0.3.0 can now get a debug warning.

## 0.3.0

**Breaking.** Delivers design_system 0.3.0 (breaking: see its Migration
notes).

**Delivers**

- `design_system` **0.3.0**, brand parsers as a contract, pinned by the git
  tag `v0.3.0` of
  [`modular-flutter-app-design-system`](https://github.com/EugenioTesio/modular-flutter-app-design-system).
  It is a breaking release: its
  [changelog](https://github.com/EugenioTesio/modular-flutter-app-design-system/blob/v0.3.0/CHANGELOG.md)
  lists what changed, and its **Migration** section shows the before and
  after code for each change.
- `switchable_state` **0.1.0**, pinned exactly, unchanged.

Both are re-exported unchanged from `package:foundations/foundations.dart`.

### Added

- Through the design system: `DsW3cBrandParser`, which reads W3C Design
  Tokens brand files, and `DsBrandParser` as a contract that other
  brand-file formats extend.

### Changed

- The library documentation names `DsW3cBrandParser` as the brand-file
  parser.
- `example/test/multi_brand_test.dart` parses the Forest brand with
  `const DsW3cBrandParser()`.

### Deprecated

None.

### Removed

None in Foundations itself. The design system removes `DsBrand.standard`,
and the static `parseJson`, `parseMap`, and `supportedSchemaVersions` of
`DsBrandParser`.

### Breaking

- Every removal above reaches micro apps through
  `package:foundations/foundations.dart`. Follow the design system's
  Migration notes:
  - `DsBrandParser.parseJson(json)` becomes
    `const DsW3cBrandParser().parseJson(json)`, and the same for
    `parseMap`.
  - `DsBrandParser.supportedSchemaVersions` becomes
    `DsW3cBrandParser.supportedSchemaVersions`.
  - `DsBrand.standard` becomes `DsBrand.whiteLabel`.

## 0.2.0

**Breaking.** Delivers design_system 0.2.0 (breaking: see its Migration
notes).

**Delivers**

- `design_system` **0.2.0**, multi-brand theming, pinned by the git tag
  `v0.2.0` of
  [`modular-flutter-app-design-system`](https://github.com/EugenioTesio/modular-flutter-app-design-system).
  It is a breaking release: its
  [changelog](https://github.com/EugenioTesio/modular-flutter-app-design-system/blob/v0.2.0/CHANGELOG.md)
  lists what changed, and its **Migration** section shows the before and
  after code for each change.
- `switchable_state` **0.1.0**, pinned exactly.

Both are re-exported unchanged from `package:foundations/foundations.dart`.

### Added

- Through the design system: brand files read by `DsBrandParser`,
  `DsBrandScope` for a micro app's own screens, `DsContrastGate`, `DsGap`,
  the `context.ds*` token getters, QA identifiers, and the developer
  guidelines overlay.
- `example/test/multi_brand_test.dart`, which checks through the single
  Foundations import that a brand file parses, brands the app and a nested
  scope, passes the contrast gate, and drives `DsGap` and
  `context.dsSpacing`.

### Changed

- The library documentation describes multi-brand theming: brands as data,
  `DsBrandScope`, `DsContrastGate`, `DsGap`, and `context.dsSpacing`.
- The example spaces its widgets with `DsGap`, and both of its
  `MaterialApp`s switch themes instantly with
  `themeAnimationStyle: AnimationStyle.noAnimation`.

### Deprecated

- Through the design system: `DsBrand.standard`, replaced by
  `DsBrand.whiteLabel` and removed in design_system 0.3.0.

### Removed

None in Foundations itself. The design system removes `DsPalette`,
`DsBrand(primary:, fontFamily:)`, the static spacing and radius constants
such as `DsSpacing.md`, and `DsColors` and `DsTypography` as theme
extensions.

### Breaking

- Every removal above reaches micro apps through
  `package:foundations/foundations.dart`. Follow the design system's
  Migration notes:
  - `SizedBox(height: DsSpacing.md)` becomes `DsGap(DsSpacingStep.md)`.
  - Padding uses `context.dsSpacing`.
  - `Theme.of(context).extension<DsColors>()` becomes `context.dsColors`.
  - A brand from a primary color becomes a brand file parsed with
    `DsBrandParser`.
- The App Shell should pass
  `themeAnimationStyle: AnimationStyle.noAnimation` to its `MaterialApp`, so
  brand and mode switches show in one frame.

## 0.1.1

Delivers design_system 0.1.1 from its own repository.

**Delivers**

- `design_system` **0.1.1**, from its own repository,
  [`modular-flutter-app-design-system`](https://github.com/EugenioTesio/modular-flutter-app-design-system),
  pinned by the git tag `v0.1.1`. See its
  [changelog](https://github.com/EugenioTesio/modular-flutter-app-design-system/blob/v0.1.1/CHANGELOG.md).
  The package, its public library, and its behavior are unchanged.
- `switchable_state` **0.1.0**, pinned exactly.

Both are re-exported unchanged from `package:foundations/foundations.dart`.

### Added

None.

### Changed

- `design_system` now comes from its own repository through a git tag,
  instead of from `packages/design_system` in this repository. Micro apps
  change no code.
- `tool/git_consumer_smoke.sh` checks that a git consumer resolves exactly
  one `design_system`, from its repository at the pinned tag.
- The README explains how to develop against a local Design System checkout.

### Deprecated

None.

### Removed

- The interim folder `packages/design_system/`.

### Breaking

None.

## 0.1.0

First release.

**Delivers**

- `design_system` **0.1.0**, the interim package in `packages/design_system`
  at this same commit. See its [changelog](packages/design_system/CHANGELOG.md).
- `switchable_state` **0.1.0**, pinned exactly.

Both are re-exported unchanged from `package:foundations/foundations.dart`.

### Added

- **Inter-module communication**: `InterModuleCommunication` with data and
  widget endpoints, `InterModuleEndpoint` (address, parameters, required
  parameters, and an optional trace name), `InterModuleCommunicationResponse`
  with `isSuccess`, the four statuses in `InterModuleStatusCode`, the shared
  codes in `InterModuleErrorCode`, the payload rule
  `InterModuleValidator.isValidPayload`, and `EndpointType`.
- **Endpoint providers**: `DataEndpointProvider` and
  `WidgetEndpointProvider`, registered in one step with `registerProviders`.
- **Capabilities**: `AppInfo`, `ApiClient` (with `ApiRequest`, `ApiResponse`,
  and the `get`/`post`/`put`/`patch`/`delete` shortcuts), `Analytics`,
  `CrashReporter`, `AppLogger` (with level shortcuts), `FeatureFlags` (bool,
  string, and number flags with defaults, and change notifications),
  `KeyValueStore` and `SecureKeyValueStore` (limited to declared keys),
  `SessionContext` (`Authenticated` and `Unauthenticated`, `UserIdentity`),
  and `DevicePermissions` (one sealed `DevicePermission` per operating-system
  permission, with options such as location access and accuracy).
- **Micro app integration**: `MicroApp`, `MicroAppContext`, and the
  router-neutral route tree `MicroAppRoute` and `MicroAppRouteGroup`, with
  `AppNavigator` and `NavigationResult`.
- **Modular app container**: `ModularAppContainer`, `ModularAppHost`, and
  `MicroAppContextFactory`. The container runs the host sequence: it checks
  ids, stored keys, and route trees, the host's own declarations
  (`ModularAppHost`: routes, delegates, stored keys, endpoints) included,
  builds one context per micro app,
  initializes the micro apps, registers their endpoints, and disposes them in
  reverse order. It hands the routes and localization delegates over as
  declared, combined (the host's first) or by micro app, and offers `requiresAuthentication`
  and `microAppIdOf` lookups by full path.
- **Outcomes and exceptions**: `Result` (`Ok` and `Err`), `ApiException`,
  `StorageException`, `NavigationException` (`RouteNotFoundException`),
  `DuplicateEndpointException`, and `ModularAppStartupException` (with
  `ModularAppStartupExceptionType`).
- **Testing support**: `package:foundations/testing.dart` with the
  inter-module conformance check `InterModuleConformance` (cases C01–C17),
  for Core and for standalone stubs.
- Value types print only names and statuses, never values, so printing a
  request, response, failure, endpoint, or identity can't leak credentials or
  personal data into logs.

### Changed

None.

### Deprecated

None.

### Removed

None.

### Breaking

None. This is the first release.
