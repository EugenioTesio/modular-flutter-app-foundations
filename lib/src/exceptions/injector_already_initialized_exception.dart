/// @docImport '../injection/injector.dart';
library;

/// Exception thrown when an injector is initialized while another one is
/// still initialized.
///
/// Use this to find a wiring mistake: two hosts running at once in one
/// isolate, or a host that never disposed its [InjectorInstance].
///
/// This is **not** returned in an `Err` like the runtime Foundations
/// exceptions: it is thrown, because nothing can recover from it at runtime.
///
/// Built-in: [Injector.init] throws it. Core disposes its [InjectorInstance]
/// when its runtime is disposed, so only one Core runtime can be live per
/// isolate.
final class InjectorAlreadyInitializedException implements Exception {
  /// Creates an injector-already-initialized exception.
  const InjectorAlreadyInitializedException();

  @override
  String toString() =>
      'InjectorAlreadyInitializedException: an injector is already '
      'initialized. Dispose its InjectorInstance before initializing another '
      'one.';
}
