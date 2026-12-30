import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

@JS('WebSocket')
extension type _BrowserWebSocket._(JSObject _) implements JSObject {
  external factory _BrowserWebSocket(JSString url);
  external int get readyState;
  external set onopen(JSFunction? handler);
  external set onmessage(JSFunction? handler);
  external set onerror(JSFunction? handler);
  external set onclose(JSFunction? handler);
  external void send(JSString data);
  external void close();
}

extension type _BrowserMessageEvent._(JSObject _) implements JSObject {
  external JSAny? get data;
}

class RealtimeChatSocket {
  _BrowserWebSocket? _socket;
  Timer? _pingTimer;
  Timer? _connectTimer;
  Completer<void>? _connectCompleter;
  int _epoch = 0;
  bool _connected = false;

  bool get isConnected => _connected && _socket?.readyState == 1;

  Future<void> connect({
    required String wsUrl,
    required void Function(Map<String, dynamic> event) onEvent,
  }) async {
    await close();
    final myEpoch = ++_epoch;
    final completer = Completer<void>();
    _connectCompleter = completer;
    _connectTimer = Timer(const Duration(seconds: 6), () {
      if (!completer.isCompleted) {
        completer.complete();
      }
    });
    try {
      final ws = _BrowserWebSocket(wsUrl.toJS);
      _socket = ws;
      ws.onopen = (() {
        if (_epoch != myEpoch) {
          try {
            ws.close();
          } catch (_) {}
          return;
        }
        _connected = true;
        _pingTimer?.cancel();
        _pingTimer = Timer.periodic(const Duration(seconds: 25), (_) {
          sendJson(const {'action': 'ping'});
        });
        if (!completer.isCompleted) completer.complete();
      }).toJS;
      ws.onmessage = ((_BrowserMessageEvent evt) {
        if (_epoch != myEpoch) return;
        final raw = evt.data;
        if (raw != null && raw.isA<JSString>()) {
          final text = (raw as JSString).toDart;
          try {
            final decoded = jsonDecode(text);
            if (decoded is Map<String, dynamic>) {
              onEvent(decoded);
            }
          } catch (_) {}
        }
      }).toJS;
      ws.onerror = (() {
        _connected = false;
        if (!completer.isCompleted) completer.complete();
      }).toJS;
      ws.onclose = (() {
        _connected = false;
        _pingTimer?.cancel();
        if (!completer.isCompleted) completer.complete();
      }).toJS;
      await completer.future;
    } catch (_) {
      await close();
    } finally {
      _connectTimer?.cancel();
      _connectTimer = null;
      if (identical(_connectCompleter, completer)) {
        _connectCompleter = null;
      }
    }
  }

  void sendJson(Map<String, dynamic> data) {
    try {
      if (_socket?.readyState == 1) {
        _socket?.send(jsonEncode(data).toJS);
      }
    } catch (_) {}
  }

  Future<void> close() async {
    ++_epoch;
    _connected = false;
    _connectTimer?.cancel();
    _connectTimer = null;
    final pending = _connectCompleter;
    _connectCompleter = null;
    if (pending != null && !pending.isCompleted) {
      pending.complete();
    }
    _pingTimer?.cancel();
    _pingTimer = null;
    final ws = _socket;
    _socket = null;
    if (ws != null) {
      try {
        ws.onopen = null;
        ws.onmessage = null;
        ws.onerror = null;
        ws.onclose = null;
        ws.close();
      } catch (_) {}
    }
  }
}
