import 'dart:async';

import 'game_transport.dart';

class SentMessage {
  SentMessage(this.event, this.data);
  final String event;
  final Map<String, dynamic> data;
}

/// Transporte falso: sirve para desarrollar la UI sin servidor y para tests.
class MockTransport implements GameTransport {
  final _status = StreamController<LinkStatus>.broadcast();
  final _messages = StreamController<ServerMessage>.broadcast();
  final List<SentMessage> sent = [];
  LinkStatus _current = LinkStatus.disconnected;

  /// Respuesta programable a cada emit (por defecto {ok:true}).
  Ack Function(String event, Map<String, dynamic> data)? onEmit;

  @override
  Stream<LinkStatus> get status => _status.stream;
  @override
  Stream<ServerMessage> get messages => _messages.stream;
  @override
  LinkStatus get current => _current;
  @override
  bool get isConnected => _current == LinkStatus.connected;

  /// Simula un cambio de estado de red.
  void simulate(LinkStatus s) {
    _current = s;
    _status.add(s);
  }

  /// Simula un evento enviado por el servidor.
  void push(String event, dynamic data) => _messages.add(ServerMessage(event, data));

  @override
  Future<void> connect() async {}
  @override
  Future<void> close() async => simulate(LinkStatus.disconnected);
  @override
  void forceReconnect() {}

  @override
  Future<Ack> emit(String event, [Map<String, dynamic>? data, Duration? timeout]) async {
    final d = data ?? <String, dynamic>{};
    sent.add(SentMessage(event, d));
    return onEmit?.call(event, d) ?? const Ack(ok: true);
  }

  @override
  void fire(String event, [Map<String, dynamic>? data]) =>
      sent.add(SentMessage(event, data ?? <String, dynamic>{}));
}
