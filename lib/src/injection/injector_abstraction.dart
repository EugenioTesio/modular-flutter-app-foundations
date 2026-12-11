/// @docImport '../micro_app/micro_app.dart';
/// @docImport '../micro_app/micro_app_context.dart';
/// @docImport 'injector.dart';
library;

import 'dart:async';

/// Function that creates an instance for a factory or lazy singleton.
///
/// Signature of the factory function used by non async factories
typedef FactoryFunc<T> = T Function();

/// Function that creates an instance asynchronously.
///
/// Signature of the factory function used by async factories
typedef FactoryFuncAsync<T> = Future<T> Function();

/// Function that releases a registered instance when it is unregistered or
/// the injector is reset.
///
/// Signature for disposing function
/// because closures like `(x){}` have a return type of Null
/// we don't use `FutureOr<void>`
typedef DisposingFunc<T> = FutureOr<T> Function(T param);

/// Contract that registers and resolves dependencies by type, and optionally
/// by name.
///
/// Use this through `Injector.I` to read the capabilities Core gives a micro
/// app, and to register the micro app's own dependencies, from anywhere in
/// the micro app.
///
/// This is **not** a constructor override: a micro app's standalone example
/// still passes fakes of the micro app's own types through its constructor.
///
/// Built-in: Core implements it over get_it and initializes it as
/// `Injector.I` when it starts. Before each micro app's
/// [MicroApp.initialize], the host registers that micro app's
/// [MicroAppContext] and each of its capabilities under the micro app's
/// [MicroApp.id] as the instance name.
///
/// Rules:
/// * Read Core's capabilities with your micro app's id as `instanceName`;
///   the context and each capability are the same instances either way.
/// * Nothing in a micro app's App Shell build can override or unregister its
///   context or capabilities: the call has no effect. A micro app's
///   standalone example may override them.
/// * [get] and [getAsync] return `null` when nothing is registered.
/// * Registering a registered type again does nothing unless `override` is
///   `true`.
///
/// Usage from a micro app:
/// ```dart
/// final analytics = Injector.I
///     .get<MicroAppContext>(instanceName: AccountsMicroApp.microAppId)!
///     .analytics;
/// final sameAnalytics = Injector.I.get<Analytics>(
///   instanceName: AccountsMicroApp.microAppId,
/// )!;
///
/// Injector.I.registerLazySingleton<AccountsRepository>(
///   () => AccountsRepository(
///     apiClient: Injector.I.get<ApiClient>(
///       instanceName: AccountsMicroApp.microAppId,
///     )!,
///   ),
/// );
/// ```
abstract class InjectorAbstraction {
  /// retrieves or creates an instance of a registered type [T]
  /// depending on the registration
  /// function used for this type or based on a name.
  /// for factories you can pass up to 2 parameters [param1],[param2]
  /// they have to match the types
  /// given at registration with `registerFactoryParam()`
  /// [type] if you want to get an instance by a Type object
  /// instead of a generic parameter.This should
  /// rarely be needed but can be useful if you have a runtime type and
  /// want to get an instance
  T? get<T extends Object>({
    dynamic param1,
    dynamic param2,
    String? instanceName,
    Type? type,
  });

  /// Returns a Future of an instance that is created by an async factory or
  /// a Singleton that is
  /// not ready with its initialization.
  /// for async factories you can pass up to 2 parameters [param1],[param2]
  /// they have to match the
  /// types given at registration with `registerFactoryParamAsync()`
  /// [type] if you want to get an instance by a Type object instead of
  /// a generic parameter.This should rarely be needed but can be useful
  /// if you have a runtime type and want to get an instance.
  Future<T?> getAsync<T extends Object>({
    String? instanceName,
    dynamic param1,
    dynamic param2,
    Type? type,
  });

  /// registers a type so that a new instance will be created on each
  /// call of [get] on that type
  /// [T] type to register
  /// [factoryFunc] factory function for this type
  /// [instanceName] if you provide a value here your factory gets
  /// registered with that name instead of a type.
  /// This should only be necessary if you need to register more
  /// than one instance of one type.
  /// [override] if `true` it replaces a previous registration.
  void registerFactory<T extends Object>(
    FactoryFunc<T> factoryFunc, {
    String? instanceName,
    bool override = false,
  });

  /// registers a type so that a new instance will be created on each
  /// call of [getAsync] on that type
  /// the creation function is executed asynchronously and
  /// has to be accessed with [getAsync]
  /// [T] type to register
  /// [factoryFunc] async factory function for this type
  /// [instanceName] if you provide a value here your factory gets
  /// registered with that name instead of a type.
  /// This should only be necessary if you need to register more than
  /// one instance of one type.
  /// [override] if `true` it replaces a previous registration.
  void registerFactoryAsync<T extends Object>(
    FactoryFuncAsync<T> factoryFunc, {
    String? instanceName,
    bool override = false,
  });

  /// registers a type as Singleton by passing an [instance] of that type
  /// that will be returned on each call of [get] on that type
  /// [T] type to register
  /// The newly registered instance will also be returned.
  /// [instanceName] if you provide a value here your instance
  /// gets registered with that
  /// name instead of a type. This should only be necessary
  /// if you need to register more
  /// than one instance of one type.
  /// If [signalsReady] is set to `true` it means that the future you can
  /// get from `allReady()`
  /// cannot complete until this instance was signalled ready by calling
  /// [signalsReady(instance)].
  /// [override] if `true` it replaces a previous registration.
  T registerSingleton<T extends Object>(
    T instance, {
    String? instanceName,
    bool? signalsReady,
    DisposingFunc<T>? dispose,
    bool override = false,
  });

  /// registers a type as Singleton by passing an asynchronous factory function
  /// which has to
  /// return the instance that will be returned on each call of [get]
  /// on that type. Therefore
  /// you have to ensure that the instance is ready before you use [get]
  /// on it or use [getAsync()]
  /// to wait for the completion.
  /// You can wait/check if the instance is ready by using `isReady()` and `isReadySync()`.
  /// [factoryFunc] is executed immediately if there are no dependencies
  /// to other Singletons
  /// (see below). As soon as it returns, this instance is marked as ready
  /// unless you don't
  /// set `signalsReady == true` [instanceName] if you provide a value here your
  /// instance gets
  /// registered with that name instead of a type. This should
  /// only be necessary if you need to
  /// register more than one instance of one type.
  /// [dependsOn] if this instance depends on other registered Singletons
  /// before it can be
  /// initialized you can either orchestrate this manually using `isReady()`
  /// or pass a list of
  /// the types that the instance depends on here. [factoryFunc]
  /// won't get executed till this
  /// types are ready. If [signalsReady] is set to `true`
  /// it means that the future you can get
  /// from `allReady()` cannot complete until this instance was signalled
  /// ready by calling [signalsReady(instance)]. In that case no automatic ready
  /// signal is made after completion of [factoryFunc]
  /// [override] if `true` it replaces a previous registration.
  void registerSingletonAsync<T extends Object>(
    FactoryFuncAsync<T> factoryFunc, {
    String? instanceName,
    Iterable<Type>? dependsOn,
    bool? signalsReady,
    DisposingFunc<T>? dispose,
    bool override = false,
  });

  /// registers a type as Singleton by passing a factory function that
  /// will be called
  /// on the first call of [get] on that type
  /// [T] type to register
  /// [factoryFunc] factory function for this type
  /// [instanceName] if you provide a value here your factory gets
  /// registered with that
  /// name instead of a type. This should only be necessary if you need
  /// to register more than one instance of one type.
  /// however you can wait for and be dependent on a LazySingleton.
  /// [override] if `true` it replaces a previous registration.
  void registerLazySingleton<T extends Object>(
    FactoryFunc<T> factoryFunc, {
    String? instanceName,
    DisposingFunc<T>? dispose,
    bool override = false,
  });

  /// Tests if an [instance] of an object or aType [T] or a name [instanceName]
  /// is registered inside GetIt
  bool isRegistered<T extends Object>({Object? instance, String? instanceName});

  /// Clears all registered types in the reverse order in which
  /// they were registered.
  /// Handy when writing unit tests or when disposing services
  /// that depend on each other.
  /// If you provided dispose function when registering they will be called
  /// [dispose] if `false` it only resets without calling any dispose
  /// functions
  /// As dispose functions can be async, you should await this function.
  Future<void> reset({bool dispose = true});

  /// Unregisters a specific instance of an object or a type [T] or an instance
  ///  with
  /// a specific [instanceName].
  ///
  /// If you have registered a dispose function, it will be called before the
  ///  instance is removed.
  ///
  /// [T] optional type to unregister
  /// [instance] optional instance to unregister
  /// [instanceName] optional name of instance to unregister
  /// [disposingFunction] optional function to call when unregistering
  ///
  /// Returns a Future that completes when the unregistering is done, as dispose
  /// functions can be async.
  /// If no instance was found matching the parameters, the method will complete
  /// without error.
  Future<void> unregister<T extends Object>({
    Object? instance,
    String? instanceName,
    FutureOr<void> Function(T)? disposingFunction,
  });

  /// Returns a [Future] that completes when all
  /// asynchronously registered singletons and all
  /// singletons with `signalsReady` set to `true`
  /// have signalled they are ready.
  ///
  /// This is useful in app bootstrap or tests to
  /// ensure all dependencies are fully initialized
  /// before proceeding with execution.
  ///
  /// - [timeout] optional duration after which the
  ///   returned [Future] will complete with an error
  ///   if not all instances are ready.
  /// - [ignorePendingAsyncCreation] if `true`, ignores
  ///   singletons still being created asynchronously.
  Future<void> allReady({
    Duration? timeout,
    bool ignorePendingAsyncCreation = false,
  });
}
