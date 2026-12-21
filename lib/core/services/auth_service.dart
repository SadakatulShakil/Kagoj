import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../error/app_exception.dart';

/// Firebase Auth. Every install signs in anonymously so the AI proxy can
/// verify who is calling and count the monthly quota per user. Google
/// Sign-In comes later, only for Drive sync (phase 11).
class AuthService {
  AuthService._internal();
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;

  /// Signs in anonymously if there is no user yet. Never throws; a failure
  /// (offline, Firebase missing) is retried by [idToken].
  Future<void> ensureSignedIn() async {
    try {
      final auth = FirebaseAuth.instance;
      if (auth.currentUser == null) await auth.signInAnonymously();
    } catch (e) {
      debugPrint('AuthService.ensureSignedIn: $e');
    }
  }

  /// A Firebase ID token for the AI proxy. Firebase caches it and refreshes
  /// it about every hour; [forceRefresh] after the server answered 401.
  Future<String> idToken({bool forceRefresh = false}) async {
    try {
      final auth = FirebaseAuth.instance;
      final user = auth.currentUser ?? (await auth.signInAnonymously()).user;
      final token = await user?.getIdToken(forceRefresh);
      if (token == null || token.isEmpty) {
        throw const AuthException(cause: 'no ID token');
      }
      return token;
    } on AppException {
      rethrow;
    } on FirebaseAuthException catch (e, s) {
      // network-request-failed while offline is a network problem.
      if (e.code == 'network-request-failed') {
        throw NetworkException(cause: e, stackTrace: s);
      }
      throw AuthException(cause: e, stackTrace: s);
    } catch (e, s) {
      throw AuthException(cause: e, stackTrace: s);
    }
  }
}
