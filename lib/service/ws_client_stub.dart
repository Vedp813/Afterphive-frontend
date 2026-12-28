class RealtimeChatSocket {
  bool get isConnected => false;

  Future<void> connect({
    required String wsUrl,
    required void Function(Map<String, dynamic> event) onEvent,
  }) async {}

  void sendJson(Map<String, dynamic> data) {}

  Future<void> close() async {}
}
