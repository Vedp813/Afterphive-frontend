import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../config.dart';
import '../theme/app_theme.dart';
import 'api_service.dart';
import 'firebase_auth_service.dart';
import 'ws_client.dart';

/// Handles Firebase Cloud Messaging (FCM) + real-time `/ws/notifications` banners.
/// Deferred permission compliance: NEVER prompts OS POST_NOTIFICATIONS on cold launch or Guest login;
/// only prompts when the user explicitly opts in via the post-action Notification Value Primer.
class NotificationService {
  static final GlobalKey<ScaffoldMessengerState> messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  static String? activeConversationId;
  static String? _registeredFcmToken;
  static StreamSubscription<RemoteMessage>? _fcmSub;
  static StreamSubscription<String>? _tokenRefreshSub;
  static final RealtimeChatSocket _userSocket = RealtimeChatSocket();
  static String _lastBannerSignature = '';
  static DateTime _lastBannerTime = DateTime.fromMillisecondsSinceEpoch(0);
  static VoidCallback? onNotificationReceived;

  static Future<void> connectForUser(
    ApiService api, {
    bool requestOsPermission = false,
  }) async {
    final accessToken = api.accessToken;
    if (accessToken == null || accessToken.isEmpty) return;

    // 1. Connect real-time user notification WebSocket silently
    try {
      await _userSocket.close();
      final wsRoot = wsRootFromApiBase(api.baseUrl);
      final wsUrl =
          '$wsRoot/ws/notifications?token=${Uri.encodeQueryComponent(accessToken)}';
      await _userSocket.connect(
        wsUrl: wsUrl,
        onEvent: (evt) {
          if (evt['event'] == 'notification' &&
              evt['data'] is Map<String, dynamic>) {
            final data = evt['data'] as Map<String, dynamic>;
            _handleIncomingAlert(
              title: (data['title'] ?? 'AfterPhive').toString(),
              body: (data['body'] ?? '').toString(),
              conversationId: data['conversation_id']?.toString(),
            );
          }
        },
      );
    } catch (_) {}

    // 2. Register FCM silently if already authorized, or prompt ONLY when explicitly requested
    final fbReady = await FirebaseAuthService.ensureFirebaseReady();
    if (!fbReady) return;

    try {
      final messaging = FirebaseMessaging.instance;
      NotificationSettings settings = await messaging.getNotificationSettings();

      if (requestOsPermission &&
          settings.authorizationStatus == AuthorizationStatus.notDetermined) {
        settings = await messaging.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
      }

      final isAuthorized =
          settings.authorizationStatus == AuthorizationStatus.authorized ||
              settings.authorizationStatus == AuthorizationStatus.provisional;
      if (!isAuthorized) return;

      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        try {
          await messaging
              .getAPNSToken()
              .timeout(const Duration(seconds: 3));
        } catch (_) {}
      }

      final tok = await messaging
          .getToken()
          .timeout(const Duration(seconds: 6));
      if (tok != null && tok.isNotEmpty) {
        _registeredFcmToken = tok;
        final platform = kIsWeb
            ? 'web'
            : (defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android');
        await api.registerFcmToken(tok, platform: platform);
      }

      await _tokenRefreshSub?.cancel();
      _tokenRefreshSub = messaging.onTokenRefresh.listen((newTok) {
        if (newTok.isNotEmpty) {
          _registeredFcmToken = newTok;
          api.registerFcmToken(newTok);
        }
      });

      await _fcmSub?.cancel();
      _fcmSub = FirebaseMessaging.onMessage.listen((RemoteMessage msg) {
        final notif = msg.notification;
        if (notif != null) {
          _handleIncomingAlert(
            title: notif.title ?? 'AfterPhive',
            body: notif.body ?? '',
            conversationId: msg.data['conversation_id']?.toString(),
          );
        }
      });
    } catch (_) {}
  }

  static Future<bool> requestSystemPushPermission(ApiService api) async {
    final fbReady = await FirebaseAuthService.ensureFirebaseReady();
    if (!fbReady) return false;
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      final granted =
          settings.authorizationStatus == AuthorizationStatus.authorized ||
              settings.authorizationStatus == AuthorizationStatus.provisional;
      if (granted) {
        await connectForUser(api, requestOsPermission: false);
      }
      return granted;
    } catch (_) {
      return false;
    }
  }

  static Future<void> closeSocketOnly() async {
    await _userSocket.close();
  }

  static Future<void> disconnect(ApiService api) async {
    await _userSocket.close();
    await _fcmSub?.cancel();
    _fcmSub = null;
    await _tokenRefreshSub?.cancel();
    _tokenRefreshSub = null;
    if (_registeredFcmToken != null && _registeredFcmToken!.isNotEmpty) {
      final tok = _registeredFcmToken!;
      _registeredFcmToken = null;
      try {
        await api
            .removeFcmToken(tok)
            .timeout(const Duration(seconds: 3));
      } catch (_) {}
    }
  }

  static void _handleIncomingAlert({
    required String title,
    required String body,
    String? conversationId,
  }) {
    onNotificationReceived?.call();

    if (conversationId != null &&
        conversationId.isNotEmpty &&
        conversationId == activeConversationId) {
      return;
    }

    final sig = '$title|$body';
    final now = DateTime.now();
    if (sig == _lastBannerSignature &&
        now.difference(_lastBannerTime).inSeconds < 3) {
      return;
    }
    _lastBannerSignature = sig;
    _lastBannerTime = now;

    final messenger = messengerKey.currentState;
    if (messenger == null) return;

    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        duration: const Duration(seconds: 4),
        backgroundColor: AppColors.textPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
                color: Colors.white,
              ),
            ),
            if (body.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                body,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  color: Colors.white.withValues(alpha: 0.88),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
