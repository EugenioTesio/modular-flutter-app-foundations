/// @docImport '../micro_app/micro_app.dart';
library;

import '../exceptions/injector_already_initialized_exception.dart';
import '../exceptions/injector_not_initialized_exception.dart';
import 'injector_abstraction.dart';

/// Access point that gives every module, as `Injector.I`, the injector the
/// host initialized.
///
/// Use this from anywhere in a micro app to read the capabilities Core gives
/// it and to register the micro app's own dependencies.
///
/// This is **not** an implementation of [InjectorAbstraction]: it only holds
/// the one a host passes to [init]. Foundations implements no contract and
/// has no dependency on get_it.
///
/// Built-in: Core initializes its own implementation when it starts, before
/// any [MicroApp.initialize], and disposes the [InjectorInstance] when its
/// runtime is disposed.
///
/// Rules:
/// * This is the one global Foundations holds, so only one host can run at a
///   time in an isolate.
/// * Reading [I] before [init] throws an [InjectorNotInitializedException].
/// * Only the holder of the [InjectorInstance] that [init] returned can empty
///   [I] again.
///
/// Usage from a micro app:
/// ```dart
/// final logger = Injector.I.get<AppLogger>(
///   instanceName: AccountsMicroApp.microAppId,
/// )!;
/// ```
///
/// Usage from a micro app test:
/// ```dart
/// final instance = Injector.init(FakeInjector());
/// addTearDown(instance.dispose);
/// ```
abstract final class Injector {
  // The one global Foundations holds: the injector the host initialized.
  static InjectorAbstraction? _current;

  /// Injector the host initialized.
  ///
  /// Throws an [InjectorNotInitializedException] when none is initialized.
  static InjectorAbstraction get I =>
      _current ?? (throw const InjectorNotInitializedException());

  /// Same as [I].
  static InjectorAbstraction get instance => I;

  /// Whether an injector is initialized.
  static bool get isInitialized => _current != null;

  /// Initializes [injector] as the injector behind [I].
  ///
  /// Parameters:
  /// * [injector] - The implementation every module reaches through
  ///   `Injector.I`.
  ///
  /// Returns the [InjectorInstance] that empties [I] again. Throws an
  /// [InjectorAlreadyInitializedException] when another injector is still
  /// initialized.
  static InjectorInstance init(InjectorAbstraction injector) {
    if (_current != null) throw const InjectorAlreadyInitializedException();
    _current = injector;
    return InjectorInstance._(injector);
  }
}

/// Handle on the injector that [Injector.init] put behind `Injector.I`.
///
/// Use this to end a host's run, or a test, with no injector initialized.
///
/// This is **not** a way to replace the injector while it is initialized:
/// initialize another one only after [dispose].
///
/// Built-in: Core keeps the handle of its injector and disposes it when its
/// runtime is disposed.
///
/// Usage from a micro app test:
/// ```dart
/// final instance = Injector.init(FakeInjector());
/// addTearDown(instance.dispose);
/// ```
final class InjectorInstance {
  InjectorInstance._(this._injector);

  final InjectorAbstraction _injector;

  /// Empties `Injector.I`, so reading it throws again.
  ///
  /// Does nothing when another injector was initialized since; it never
  /// touches the registrations.
  void dispose() {
    if (identical(Injector._current, _injector)) Injector._current = null;
  }
}
