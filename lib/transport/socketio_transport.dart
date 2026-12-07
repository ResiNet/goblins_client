import 'dart:async';

import 'package:socket_io_client/socket_io_client.dart' as io;

import 'game_transport.dart';

/// Implementación real sobre Socket.IO v4 (el servidor usa EIO=4).
class SocketIoTransport implements GameTransport {
  SocketIoTransport({this.baseUrl = 'https://goblinsgambit.io'});

  final String baseUrl;
  io.Socket? _socket;
  bool _manualClose = false;
  LinkStatus _current = LinkStatus.disconnected;
  final _status = StreamController<LinkStatus>.broadcast();
  final _messages = StreamController<ServerMessage>.broadcast();

  @override
  Stream<LinkStatus> get status => _status.stream;
  @override
  Stream<ServerMessage> get messages => _messages.stream;
  @override
  LinkStatus get current => _current;
  @override
  bool get isConnected => _socket?.connected ?? false;

  void _set(LinkStatus s) {
    if (s == _current) return;
    _current = s;
    _status.add(s);
  }

  @override
  Future<void> connect() async {
    if (_socket != null) return;
    _manualClose = false;
    final s = io.io(
      baseUrl,
      io.OptionBuilder()
          .setTransports(['websocket']) // el sitio acepta WS directo
          .disableAutoConnect()
          .enableReconnection() // reintentos con backoff
          .setReconnectionDelay(500)
          .setReconnectionDelayMax(5000)
          .build(),
    );
    _socket = s;

    s.onConnect((_) => _set(LinkStatus.connected));
    s.onDisconnect((reason) {
      if (_manualClose) {
        _set(LinkStatus.disconnected);
        return;
      }
      _set(LinkStatus.reconnecting);
      // Si el servidor cierra a propósito, Socket.IO NO reintenta solo.
      if (reason == 'io server disconnect') s.connect();
    });
    s.onConnectError((_) => _set(LinkStatus.reconnecting));
    s.onAny((event, data) => _messages.add(ServerMessage(event, data)));

    _set(LinkStatus.connecting);
    s.connect();
  }

  @override
  void forceReconnect() {
    final s = _socket;
    if (s == null) {
      connect();
      return;
    }
    if (!s.connected) {
      _set(LinkStatus.reconnecting);
      s.connect();
    }
  }

  @override
  Future<Ack> emit(String event, [Map<String, dynamic>? data, Duration? timeout]) {
    final s = _socket;
    if (s == null || !s.connected) {
      return Future.value(Ack.failure('NOT_CONNECTED', 'Sin conexión'));
    }
    final c = Completer<Ack>();
    s.emitWithAck(event, data ?? <String, dynamic>{}, ack: (res) {
      if (!c.isCompleted) c.complete(Ack.fromRaw(res));
    });
    return c.future.timeout(
      timeout ?? const Duration(seconds: 8),
      onTimeout: () => Ack.failure('TIMEOUT', 'El servidor no respondió'),
    );
  }

  @override
  void fire(String event, [Map<String, dynamic>? data]) {
    final s = _socket;
    if (s != null && s.connected) s.emit(event, data ?? <String, dynamic>{});
  }

  @override
  Future<void> close() async {
    _manualClose = true;
    _socket?.dispose();
    _socket = null;
    _set(LinkStatus.disconnected);
  }
}
