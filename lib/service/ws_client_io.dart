import 'dart:async';
import 'dart:convert';
import 'dart:io';

class RealtimeChatSocket {
  WebSocket? _socket;
  StreamSubscription<dynamic>? _sub;
  Timer? _connectTimer;
  Completer<WebSocket?>? _connectCompleter;
  int _epoch = 0;

  bool get isConnected => _socket != null;

  Future<void> connect({
    required String wsUrl,
    required void Function(Map<String, dynamic> event) onEvent,
  }) async {
    await close();
    final myEpoch = ++_epoch;
    final completer = Completer<WebSocket?>();
    _connectCompleter = completer;
    _connectTimer = Timer(const Duration(seconds: 8), () {
      if (!completer.isCompleted) {
        completer.complete(null);
      }
    });

    unawaited(
      WebSocket.connect(wsUrl).then<void>(
        (ws) {
          if (_epoch != myEpoch || completer.isCompleted) {
            unawaited(ws.close());
            return;
          }
          completer.complete(ws);
        },
        onError: (_) {
          if (!completer.isCompleted) {
            completer.complete(null);
          }
        },
      ),
    );

    final ws = await completer.future;
    _connectTimer?.cancel();
    _connectTimer = null;
    if (identical(_connectCompleter, completer)) {
      _connectCompleter = null;
    }

    if (ws == null || _epoch != myEpoch) {
      if (ws != null) {
        try {
          await ws.close();
        } catch (_) {}
      }
      return;
    }

    try {
      _socket = ws;
      _sub = ws.listen(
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
      await close();
    }
  }

  void sendJson(Map<String, dynamic> data) {
    try {
      _socket?.add(jsonEncode(data));
    } catch (_) {}
  }

  Future<void> close() async {
    ++_epoch;
    _connectTimer?.cancel();
    _connectTimer = null;
    final pending = _connectCompleter;
    _connectCompleter = null;
    if (pending != null && !pending.isCompleted) {
      pending.complete(null);
    }
    final sub = _sub;
    final sock = _socket;
    _sub = null;
    _socket = null;
    if (sub != null) {
      try {
        await sub.cancel().timeout(const Duration(milliseconds: 500));
      } catch (_) {}
    }
    if (sock != null) {
      try {
        await sock.close().timeout(const Duration(milliseconds: 500));
      } catch (_) {}
    }
  }
}
