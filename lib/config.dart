import 'package:flutter/foundation.dart';

/// Default backend URL.
/// After deploying `afterphive-backend` on Render for free, update `productionRenderUrl`
/// (or build with `--dart-define=API_BASE_URL=https://<your-service>.onrender.com/api/v1`).
const String productionRenderUrl =
    'https://afterphive-backend.onrender.com/api/v1';

String get defaultBaseUrl {
  const envUrl = String.fromEnvironment('API_BASE_URL', defaultValue: '');
  if (envUrl.isNotEmpty) return envUrl;
  if (productionRenderUrl.isNotEmpty) return productionRenderUrl;

  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    return 'http://10.0.2.2:8000/api/v1';
  }
  return 'http://127.0.0.1:8000/api/v1';
}

/// Web OAuth 2.0 Client ID from Firebase (`awalk-145dc` google-services.json, client_type 3).
/// Required on Android so GoogleSignIn mints an ID token for Firebase Auth.
const String googleWebClientId =
    '585524272623-0466a5defa63s2kqn2v7b0i86n1f4ebm.apps.googleusercontent.com';

/// iOS OAuth 2.0 Client ID (`CLIENT_ID` inside `ios/Runner/GoogleService-Info.plist`).
const String googleIosClientId =
    '585524272623-jpn4a5qkq21govb5js68icojun46u4s7.apps.googleusercontent.com';

/// Converts an HTTP API base URL like `https://app.onrender.com/api/v1`
/// into a WebSocket root URL like `wss://app.onrender.com`.
String wsRootFromApiBase(String apiBase) {
  var trimmed = apiBase.trim();
  if (trimmed.endsWith('/')) {
    trimmed = trimmed.substring(0, trimmed.length - 1);
  }
  if (trimmed.endsWith('/api/v1')) {
    trimmed = trimmed.substring(0, trimmed.length - '/api/v1'.length);
  }
  if (trimmed.startsWith('https://')) {
    return 'wss://${trimmed.substring('https://'.length)}';
  }
  if (trimmed.startsWith('http://')) {
    return 'ws://${trimmed.substring('http://'.length)}';
  }
  return trimmed;
}

/// Public share base URL for viral 'Fill the Court' Game Pass links (`/plan/<short_code>`).
String get publicShareBaseUrl {
  const envShare = String.fromEnvironment('PUBLIC_SHARE_BASE_URL', defaultValue: '');
  if (envShare.isNotEmpty) return envShare;
  var root = defaultBaseUrl.trim();
  if (root.endsWith('/')) root = root.substring(0, root.length - 1);
  if (root.endsWith('/api/v1')) {
    root = root.substring(0, root.length - '/api/v1'.length);
  }
  return root;
}

/// Generous timeout so Render free-tier cold wakes (~20-25s after idle) succeed smoothly.
const Duration apiTimeout = Duration(seconds: 45);
