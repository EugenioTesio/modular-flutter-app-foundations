/// @docImport '../capabilities/session_context.dart';
/// @docImport 'app_session_broadcast.dart';
/// @docImport 'app_session_owner.dart';
library;

import 'package:flutter/foundation.dart';

import 'app_session.dart';
import 'app_session_end_reason.dart';

/// Event that announces a change to the user's session: started, refreshed,
/// or ended.
///
/// Use this in the micro app that owns the login flow, to announce a
/// sign-in with [AppSessionStarted] and a sign-out with [AppSessionEnded] on
/// [AppSessionOwner.sessionEvents]. It is `sealed`, so a `switch` over it is
/// checked for exhaustiveness.
///
/// This is **not** for other micro apps: [AppSessionStarted] and
/// [AppSessionRefreshed] carry tokens. Other micro apps see the change as a
/// [SessionState] on [SessionContext.changes].
///
/// Built-in: the App Shell carries these events on its
/// [AppSessionBroadcast]. Core applies each one, broadcasts
/// [AppSessionRefreshed] after every refresh, and broadcasts
/// [AppSessionEnded] when it ends the session itself.
///
/// Usage from a session owner:
/// ```dart
/// _events.add(AppSessionStarted(session));
/// _events.add(const AppSessionEnded(AppSessionEndReason.signedOut));
/// ```
@immutable
sealed class AppSessionEvent {
  const AppSessionEvent();
}

/// Event that announces a new session after a sign-in.
///
/// Rules:
/// * It replaces any session Core holds, even one whose tokens are still
///   valid.
/// * When [session] is for the same user, the session stays signed in, with
///   no sign-out in between.
final class AppSessionStarted extends AppSessionEvent {
  /// Creates a session-started event.
  ///
  /// Parameters:
  /// * [session] - The new session.
  const AppSessionStarted(this.session);

  /// New session, which replaces any session held.
  final AppSession session;

  @override
  bool operator ==(Object other) =>
      other is AppSessionStarted && other.session == session;

  @override
  int get hashCode => Object.hash(AppSessionStarted, session);

  @override
  String toString() => 'AppSessionStarted($session)';
}

/// Event that announces the tokens of a refresh.
///
/// Built-in: only Core broadcasts it, after [AppSessionOwner.refresh]
/// returns new tokens. The owner never emits it.
final class AppSessionRefreshed extends AppSessionEvent {
  /// Creates a session-refreshed event.
  ///
  /// Parameters:
  /// * [session] - The session with the refreshed tokens.
  const AppSessionRefreshed(this.session);

  /// Session with the refreshed tokens.
  final AppSession session;

  @override
  bool operator ==(Object other) =>
      other is AppSessionRefreshed && other.session == session;

  @override
  int get hashCode => Object.hash(AppSessionRefreshed, session);

  @override
  String toString() => 'AppSessionRefreshed($session)';
}

/// Event that announces the end of the session, and why.
///
/// Built-in: the owner emits it with [AppSessionEndReason.signedOut]. Core
/// broadcasts it with the other reasons when it ends the session itself.
final class AppSessionEnded extends AppSessionEvent {
  /// Creates a session-ended event.
  ///
  /// Parameters:
  /// * [reason] - Why the session ended.
  const AppSessionEnded(this.reason);

  /// Reason the session ended.
  final AppSessionEndReason reason;

  @override
  bool operator ==(Object other) =>
      other is AppSessionEnded && other.reason == reason;

  @override
  int get hashCode => Object.hash(AppSessionEnded, reason);

  @override
  String toString() => 'AppSessionEnded(${reason.name})';
}
