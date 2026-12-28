import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../config.dart';
import '../firebase_options.dart';
import 'api_service.dart';

class FirebaseLoginResult {
  final String idToken;
  final String? displayName;
  final String? email;

  const FirebaseLoginResult({
    required this.idToken,
    this.displayName,
    this.email,
  });
}

class FirebaseAuthService {
  static bool _googleInitialized = false;

  static Future<bool> ensureFirebaseReady() async {
    if (Firebase.apps.isNotEmpty) return true;
    try {
      final opts = DefaultFirebaseOptions.currentPlatformOrNull;
      if (opts != null) {
        await Firebase.initializeApp(options: opts);
      } else {
        await Firebase.initializeApp();
      }
      return true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Firebase native config not added yet: $e');
      }
      return false;
    }
  }

  static Future<void> _ensureGoogleSignInInitialized() async {
    if (_googleInitialized) return;
    final isApple = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS);
    await GoogleSignIn.instance.initialize(
      clientId: (isApple && googleIosClientId.isNotEmpty)
          ? googleIosClientId
          : null,
      serverClientId:
          googleWebClientId.isNotEmpty ? googleWebClientId : null,
    );
    _googleInitialized = true;
  }

  /// Launches 1-tap Google Sign-In on Android, iOS, or Web, signs into Firebase Auth,
  /// and returns the verified RS256 Firebase ID token.
  static Future<FirebaseLoginResult?> signInWithGoogle() async {
    final ready = await ensureFirebaseReady();
    if (!ready) {
      throw const ApiException(
        'iOS Firebase file not added yet: download GoogleService-Info.plist from Firebase Console and place it in ios/Runner/GoogleService-Info.plist.',
      );
    }

    // Flutter Web uses Firebase Auth popup flow natively
    if (kIsWeb) {
      try {
        final provider = GoogleAuthProvider()..addScope('email');
        final userCred = await FirebaseAuth.instance.signInWithPopup(provider);
        final token = await userCred.user?.getIdToken();
        if (token == null || token.isEmpty) {
          throw const ApiException('Failed to obtain Firebase ID token.');
        }
        return FirebaseLoginResult(
          idToken: token,
          displayName: userCred.user?.displayName,
          email: userCred.user?.email,
        );
      } on FirebaseAuthException catch (e) {
        if (e.code == 'popup-closed-by-user' ||
            e.code == 'cancelled-popup-request') {
          return null;
        }
        throw ApiException('Google Sign-In failed: ${e.message ?? e.code}');
      }
    }

    // Android & iOS native GoogleSignIn flow
    try {
      await _ensureGoogleSignInInitialized();
      final GoogleSignInAccount account =
          await GoogleSignIn.instance.authenticate(scopeHint: const ['email']);
      final String? googleIdToken = account.authentication.idToken;
      if (googleIdToken == null || googleIdToken.isEmpty) {
        await GoogleSignIn.instance.signOut();
        throw const ApiException(
          'Google Sign-In returned no ID token. Make sure your SHA-1 fingerprint is added in Firebase Project Settings.',
        );
      }

      final credential = GoogleAuthProvider.credential(idToken: googleIdToken);
      final userCred =
          await FirebaseAuth.instance.signInWithCredential(credential);
      final firebaseIdToken = await userCred.user?.getIdToken();
      if (firebaseIdToken == null || firebaseIdToken.isEmpty) {
        await GoogleSignIn.instance.signOut();
        throw const ApiException('Failed to obtain Firebase ID token.');
      }

      return FirebaseLoginResult(
        idToken: firebaseIdToken,
        displayName: userCred.user?.displayName ?? account.displayName,
        email: userCred.user?.email ?? account.email,
      );
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return null;
      }
      throw ApiException(
        'Google Sign-In error (${e.code.name}). Ensure your SHA-1 fingerprint is added in Firebase Console → Android app (com.afterphive.app).',
      );
    } on FirebaseAuthException catch (e) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
      throw ApiException('Firebase Auth error: ${e.message ?? e.code}');
    }
  }

  static Future<void> signOutSafely() async {
    try {
      if (_googleInitialized) {
        await GoogleSignIn.instance.signOut();
      }
    } catch (_) {}
    try {
      if (Firebase.apps.isNotEmpty) {
        await FirebaseAuth.instance.signOut();
      }
    } catch (_) {}
  }
}
