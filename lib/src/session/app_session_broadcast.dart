/// @docImport '../capabilities/session_context.dart';
/// @docImport '../micro_app/micro_app_context.dart';
/// @docImport 'app_session.dart';
library;

import 'app_session_event.dart';
import 'app_session_owner.dart';

/// Contract that carries every session event from the session owner to
/// Core.
///
/// Use this in the App Shell, or in a micro app's example host: implement it
/// once, construct the auth micro app, and pipe its
/// [AppSessionOwner.sessionEvents] into [broadcast]. Then pass both to
/// Core's bootstrap.
///
/// This is **not** for micro apps, and it is **not** part of
/// [MicroAppContext]: its events carry tokens. Micro apps read the session
/// through [SessionContext], which Core derives from these events and which
/// holds only the user's identity.
///
/// Built-in: Core listens to [events] before any micro app initializes,
/// keeps the [AppSession] of each event, and publishes the signed-in or
/// signed-out state to every micro app. Core also calls [broadcast] itself,
/// with [AppSessionRefreshed] after each refresh and with [AppSessionEnded]
/// when it ends the session. Tokens flow only from the session owner,
/// through the App Shell's session broadcast, to Core, and from Core to the
/// backend.
///
/// Rules:
/// * Deliver events in the order [broadcast] received them, to every
///   listener of [events].
/// * Keep no global instance: the host creates one and passes it where it
///   is needed.
/// * Never log, report, or show an event: [AppSessionStarted] and
///   [AppSessionRefreshed] carry tokens.
///
/// Usage from the App Shell:
/// ```dart
/// final class ShellSessionBroadcast extends AppSessionBroadcast {
///   final _controller = StreamController<AppSessionEvent>.broadcast();
///
///   @override
///   Stream<AppSessionEvent> get events => _controller.stream;
///
///   @override
///   void broadcast(AppSessionEvent event) => _controller.add(event);
///
///   @override
///   Future<void> close() => _controller.close();
/// }
///
/// final sessions = ShellSessionBroadcast();
/// final auth = AuthMicroApp();
/// auth.sessionEvents.listen(sessions.broadcast);
/// ```
abstract class AppSessionBroadcast {
  /// Creates a session broadcast.
  const AppSessionBroadcast();

  /// Broadcast stream of every session event, in order.
  ///
  /// It does not replay past events: Core listens before any micro app
  /// initializes.
  Stream<AppSessionEvent> get events;

  /// Sends [event] to every listener of [events].
  ///
  /// Parameters:
  /// * [event] - The event to send, from the session owner or from Core.
  ///
  /// Never throws while the broadcast is open.
  void broadcast(AppSessionEvent event);

  /// Closes [events], so no further event is delivered.
  ///
  /// Returns once the stream is closed. The host calls it when the app shuts
  /// down.
  Future<void> close();
}
