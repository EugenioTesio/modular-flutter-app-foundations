/// @docImport '../capabilities/crash_reporter.dart';
/// @docImport '../capabilities/session_context.dart';
/// @docImport 'session_keeper.dart';
/// @docImport 'session_source.dart';
library;

import 'package:flutter/foundation.dart';

import '../capabilities/session_context.dart';
import 'session_tokens.dart';

/// Value that the session source hands Core when a user signs in.
///
/// Use this in the micro app that owns the login flow: once the backend has
/// accepted the user's credentials, pass a grant to [SessionKeeper.grant].
///
/// This is **not** the session state that micro apps see: they read
/// [SessionContext.current], which holds the [identity] but never the
/// [tokens].
///
/// Built-in: Core replaces any tokens it holds with [tokens], even valid ones,
/// and moves the session to [Authenticated] with [identity]. A grant for the
/// same [UserIdentity.userId] keeps the user signed in, with no sign-out in
/// between. A grant for another user switches the session to that user.
///
/// Rules:
/// * Give [identity] an opaque, stable [UserIdentity.userId], never an email
///   address or a phone number. Core sets it as the crash reporter's
///   pseudonymous identifier through [CrashReporter.setUserIdentifier].
/// * [toString] shows only the user's id and masked tokens.
///
/// Usage from a session source:
/// ```dart
/// await keeper.grant(
///   SessionGrant(
///     identity: UserIdentity(userId: body['sub'] as String),
///     tokens: tokens,
///   ),
/// );
/// ```
@immutable
final class SessionGrant {
  /// Creates a session grant.
  ///
  /// Parameters:
  /// * [identity] - The user who signed in.
  /// * [tokens] - The tokens of the new session.
  const SessionGrant({required this.identity, required this.tokens});

  /// User who signed in.
  ///
  /// Its [UserIdentity.userId] must be opaque and stable, because Core uses
  /// it as the crash reporter's pseudonymous identifier.
  final UserIdentity identity;

  /// Tokens of the new session.
  final SessionTokens tokens;

  @override
  bool operator ==(Object other) =>
      other is SessionGrant &&
      other.identity == identity &&
      other.tokens == tokens;

  @override
  int get hashCode => Object.hash(identity, tokens);

  /// Returns a description with the user's id and the masked tokens, so
  /// printing a grant never leaks tokens or personal data.
  @override
  String toString() => 'SessionGrant($identity, $tokens)';
}
