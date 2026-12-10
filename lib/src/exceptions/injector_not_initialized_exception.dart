/// @docImport '../injection/injector.dart';
library;

/// Exception thrown when `Injector.I` is read before a host initialized an
/// injector.
///
/// Use this to find a wiring mistake: code that reads `Injector.I` outside a
/// running host, such as a micro app test that forgot to initialize one.
///
/// This is **not** returned in an `Err` like the runtime Foundations
/// exceptions: it is thrown, because nothing can recover from it at runtime.
///
/// Built-in: [Injector.I] and [Injector.instance] throw it until
/// [Injector.init] is called, and again after the [InjectorInstance] is
/// disposed.
///
/// Usage from a micro app test:
/// ```dart
/// final instance = Injector.init(FakeInjector());
/// addTearDown(instance.dispose);
/// ```
final class InjectorNotInitializedException implements Exception {
  /// Creates an injector-not-initialized exception.
  const InjectorNotInitializedException();

  @override
  String toString() =>
      'InjectorNotInitializedException: no injector is initialized. The host '
      'initializes one with Injector.init before it starts the micro apps.';
}
