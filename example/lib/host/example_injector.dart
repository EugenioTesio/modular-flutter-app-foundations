import 'dart:async';

import 'package:foundations/foundations.dart';
import 'package:get_it/get_it.dart' as get_it;

/// The example host's injector: an [InjectorAbstraction] over its own get_it
/// instance, never `GetIt.I`.
///
/// [get] and [getAsync] return `null` when nothing is registered or creating
/// the instance throws; registering a registered type does nothing unless
/// `override` is `true`.
final class ExampleInjector implements InjectorAbstraction {
  final get_it.GetIt _getIt = get_it.GetIt.asNewInstance();

  @override
  T? get<T extends Object>({
    dynamic param1,
    dynamic param2,
    String? instanceName,
    Type? type,
  }) {
    if (!_getIt.isRegistered<T>(instanceName: instanceName)) return null;
    try {
      return _getIt.get<T>(
        instanceName: instanceName,
        param1: param1,
        param2: param2,
        type: type,
      );
    } on Object {
      return null;
    }
  }

  @override
  Future<T?> getAsync<T extends Object>({
    String? instanceName,
    dynamic param1,
    dynamic param2,
    Type? type,
  }) async {
    if (!_getIt.isRegistered<T>(instanceName: instanceName)) return null;
    try {
      return await _getIt.getAsync<T>(
        instanceName: instanceName,
        param1: param1,
        param2: param2,
        type: type,
      );
    } on Object {
      return null;
    }
  }

  /// Returns whether a registration may be (re)made: `true` when none
  /// exists, or after removing it when [override] is `true`.
  bool _makeRoom<T extends Object>(String? instanceName, bool override) {
    if (!_getIt.isRegistered<T>(instanceName: instanceName)) return true;
    if (!override) return false;
    _getIt.unregister<T>(instanceName: instanceName);
    return true;
  }

  @override
  void registerFactory<T extends Object>(
    FactoryFunc<T> factoryFunc, {
    String? instanceName,
    bool override = false,
  }) {
    if (!_makeRoom<T>(instanceName, override)) return;
    _getIt.registerFactory<T>(factoryFunc, instanceName: instanceName);
  }

  @override
  void registerFactoryAsync<T extends Object>(
    FactoryFuncAsync<T> factoryFunc, {
    String? instanceName,
    bool override = false,
  }) {
    if (!_makeRoom<T>(instanceName, override)) return;
    _getIt.registerFactoryAsync<T>(factoryFunc, instanceName: instanceName);
  }

  @override
  void registerLazySingleton<T extends Object>(
    FactoryFunc<T> factoryFunc, {
    String? instanceName,
    DisposingFunc<T>? dispose,
    bool override = false,
  }) {
    if (!_makeRoom<T>(instanceName, override)) return;
    _getIt.registerLazySingleton<T>(
      factoryFunc,
      instanceName: instanceName,
      dispose: dispose,
    );
  }

  @override
  T registerSingleton<T extends Object>(
    T instance, {
    String? instanceName,
    bool? signalsReady,
    DisposingFunc<T>? dispose,
    bool override = false,
  }) {
    if (!_makeRoom<T>(instanceName, override)) {
      return _getIt.get<T>(instanceName: instanceName);
    }
    return _getIt.registerSingleton<T>(
      instance,
      instanceName: instanceName,
      signalsReady: signalsReady,
      dispose: dispose,
    );
  }

  @override
  void registerSingletonAsync<T extends Object>(
    FactoryFuncAsync<T> factoryFunc, {
    String? instanceName,
    Iterable<Type>? dependsOn,
    bool? signalsReady,
    DisposingFunc<T>? dispose,
    bool override = false,
  }) {
    if (!_makeRoom<T>(instanceName, override)) return;
    _getIt.registerSingletonAsync<T>(
      factoryFunc,
      instanceName: instanceName,
      dependsOn: dependsOn,
      signalsReady: signalsReady,
      dispose: dispose,
    );
  }

  @override
  bool isRegistered<T extends Object>({
    Object? instance,
    String? instanceName,
  }) => _getIt.isRegistered<T>(instance: instance, instanceName: instanceName);

  @override
  Future<void> reset({bool dispose = true}) => _getIt.reset(dispose: dispose);

  @override
  Future<void> unregister<T extends Object>({
    Object? instance,
    String? instanceName,
    FutureOr<void> Function(T)? disposingFunction,
  }) async {
    if (!_getIt.isRegistered<T>(
      instance: instance,
      instanceName: instanceName,
    )) {
      return;
    }
    await _getIt.unregister<T>(
      instance: instance,
      instanceName: instanceName,
      disposingFunction: disposingFunction,
    );
  }

  @override
  Future<void> allReady({
    Duration? timeout,
    bool ignorePendingAsyncCreation = false,
  }) => _getIt.allReady(
    timeout: timeout,
    ignorePendingAsyncCreation: ignorePendingAsyncCreation,
  );
}
