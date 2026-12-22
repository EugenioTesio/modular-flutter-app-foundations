# Foundations Constitution

The **local** constitution of Foundations, the shared contracts of the modular Flutter app. It adds to the [global constitution](https://github.com/EugenioTesio/modular-flutter-app-container/blob/main/.specify/memory/constitution.md) (`.specify/memory/constitution.md` in the container repository), and never relaxes it.

**Extends**: global constitution 1.x

## Core Principles

### I. Contracts Only

`lib/` MUST hold only:

- contracts and their typedefs;
- value types, and the sealed variants of a contract's vocabulary, such as `Ok`/`Err` and `MicroAppRoute`;
- `…Exception` types;
- `ModularAppContainer`, which runs the contracts and implements none;
- `Injector`, the access point that holds the injector a host initializes.

A concrete class in `lib/` MUST NOT implement, extend, or mix in a contract.

```mermaid
flowchart TD
    subgraph lib["foundations/lib"]
        contracts["Contracts<br/>capabilities, routing,<br/>inter-module, MicroApp"]
        values["Value types<br/>and exceptions"]
        container["ModularAppContainer"]
        access["Injector.I"]
        testing["testing.dart<br/>conformance cases"]
    end
    core["Core<br/>implements"]
    apps["Micro apps<br/>use"]
    core -. implements .-> contracts
    core -->|"runs"| container
    core -->|"initializes"| access
    core -->|"must pass"| testing
    apps --> contracts
    apps --> values
    apps --> access
```

**Checked by**: `test/architecture/no_implementations_test.dart`.

### II. A Small, Neutral Surface

- The 12 capabilities are fixed. A new one needs an approved specification before any code.
- The public surface MUST NOT expose a vendor, router, or state-library type.
- Feature models, business entitlements, and tokens MUST NOT be added. They belong to the micro app that owns them.
- `SessionContext` stays read-only and identity-only.
- Foundations' own reactive contracts are Dart streams, not state stores, so a consumer can't overwrite them.

**Rationale**: everything exported here is something every module has to live with.

### III. Four Runtime Dependencies

- Runtime dependencies MUST be exactly `flutter`, `design_system`, `switchable_state`, and `equatable`.
- Each of the last three has one `export` line, with no `show`, `hide`, wrapper, or rename, and one exact version: a git tag for `design_system`, a pinned number for the others.
- State adapters, state libraries, router packages, and `get_it` are for development only.

**Checked by**: `test/architecture/dependency_rules_test.dart` and `ambiguous_exports_test.dart`.

### IV. One Recorded Global

`Injector._current` is the only mutable static field allowed. Everything else MUST be free of `static` mutable fields and top-level variables. `Injector.init` refuses a second injector while one is live, and disposing its `InjectorInstance` empties the slot.

**Checked by**: `test/architecture/no_global_state_test.dart`.

### V. Errors Are Values, Wiring Mistakes Are Not

- An operation that can fail returns a `Result`, with an `…Exception` that has exactly one type and no vendor detail.
- A wiring mistake, such as a duplicate address, key, or path, is thrown at startup and names every culprit.
- A provider that isn't in the build is a normal outcome (404), not an error.

### VI. Behavior Is Proven Once, for Everyone

- Each rule of inter-module communication MUST have a case in `InterModuleConformance`, which any implementation can run through `package:foundations/testing.dart`.
- A provider, a route, and a micro app MUST stay testable alone, without Core.
- Line coverage of `lib/` MUST be at least 90%.

### VII. Every Change Is Weighed for Every Consumer

- Each pull request MUST say whether it is compatible or breaking, for callers **and** for implementers. A new method on an interface breaks every implementer.
- A new `DevicePermission` variant needs a Core release that maps it before hosts can adopt it.
- Each release MUST state the `design_system`, `switchable_state`, and `equatable` versions it delivers.

```mermaid
flowchart TD
    change["Change to lib/"] --> q1{"Removes, renames, or<br/>changes a public element?"}
    q1 -->|"yes"| breaking["Breaking<br/>minor bump below 1.0.0<br/>+ migration notes"]
    q1 -->|"no"| q2{"Adds a member an<br/>implementer must write?"}
    q2 -->|"yes"| breaking
    q2 -->|"no"| q3{"Adopts a breaking release<br/>of a delivered package?"}
    q3 -->|"yes"| breaking
    q3 -->|"no"| compatible["Compatible"]
```

## Local Constraints

- Developing against an unreleased Design System uses a git-ignored `pubspec_overrides.yaml` that points to `../design-system`.
- The example in `example/` shows a data endpoint and a widget endpoint with every standard outcome. It MAY implement contracts, because it isn't part of `lib/`.

## Quality Gates

These add to the global gates:

| Gate | Command |
|------|---------|
| Coverage of `lib/`, at least 90% | `flutter test --coverage` |
| A git consumer resolves one version of everything | `tool/git_consumer_smoke.sh` |

## Governance

The global constitution's rules on precedence, amendments, versioning, and compliance apply. A change to this file goes through a pull request in this repository. `CLAUDE.md` and `.github/pull_request_template.md` explain how to follow these rules day to day.

**Version**: 1.0.0 | **Ratified**: 2026-12-22 | **Last Amended**: 2026-12-22
