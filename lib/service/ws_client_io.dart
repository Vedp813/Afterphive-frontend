import 'dart:async';
import 'dart:convert';
import 'dart:io';

class RealtimeChatSocket {
  WebSocket? _socket;
  StreamSubscription<dynamic>? _sub;

  bool get isConnected => _socket != null;

  Future<void> connect({
    required String wsUrl,
    required void Function(Map<String, dynamic> event) onEvent,
  }) async {
    await close();
    try {
      _socket = await WebSocket.connect(wsUrl)
          .timeout(const Duration(seconds: 8));
      _sub = _socket!.listen(
        (dynamic raw) {
          if (raw is String) {
            try {
              final decoded = jsonDecode(raw);
              if (decoded is Map<String, dynamic>) {
                onEvent(decoded);
              }
            } catch (_) {}
          }
        },
        onError: (_) => close(),
        onDone: () => close(),
      );
    } catch (_) {
      // Graceful fallback: ChatRoomScreen also runs smart polling sync
      await close();
    }
  }

  void sendJson(Map<String, dynamic> data) {
    try {
      _socket?.add(jsonEncode(data));
    } catch (_) {}
  }

  Future<void> close() async {
    final sub = _sub;
    final sock = _socket;
    _sub = null;
    _socket = null;
    await sub?.cancel();
    try {
      await sock?.close();
    } catch (_) {}
  }
}
