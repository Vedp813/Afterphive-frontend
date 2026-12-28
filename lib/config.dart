import 'package:flutter/foundation.dart';

/// Default backend URL.
/// After deploying `afterphive-backend` on Render for free, update `productionRenderUrl`
/// (or build with `--dart-define=API_BASE_URL=https://<your-service>.onrender.com/api/v1`).
const String productionRenderUrl = '';

String get defaultBaseUrl {
  const envUrl = String.fromEnvironment('API_BASE_URL', defaultValue: '');
  if (envUrl.isNotEmpty) return envUrl;
  if (productionRenderUrl.isNotEmpty) return productionRenderUrl;

  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    // Standard Android emulator alias to host machine port 8000
    return 'http://10.0.2.2:8000/api/v1';
  }
  return 'http://127.0.0.1:8000/api/v1';
}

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

/// Generous timeout so Render free-tier cold wakes (~20-25s after idle) succeed smoothly.
const Duration apiTimeout = Duration(seconds: 45);
