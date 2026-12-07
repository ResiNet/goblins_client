import 'dart:async';

enum LinkStatus { disconnected, connecting, connected, reconnecting }

class ServerMessage {
  const ServerMessage(this.event, this.data);
  final String event;
  final dynamic data;
}

/// Respuesta (ack) del servidor: {ok:true,...} o {ok:false,error:{code,message}}.
class Ack {
  const Ack({required this.ok, this.data = const {}, this.errorCode, this.errorMessage});

  factory Ack.failure(String code, String message) =>
      Ack(ok: false, errorCode: code, errorMessage: message);

  factory Ack.fromRaw(dynamic raw) {
    var r = raw;
    if (r is List && r.isNotEmpty) r = r.first;
    if (r is Map) {
      final m = Map<String, dynamic>.from(r);
      final err = m['error'];
      return Ack(
        ok: m['ok'] == true,
        data: m,
        errorCode: err is Map ? err['code']?.toString() : null,
        errorMessage: err is Map ? err['message']?.toString() : null,
      );
    }
    return Ack.failure('BAD_ACK', 'Respuesta inesperada del servidor');
  }

  final bool ok;
  final Map<String, dynamic> data;
  final String? errorCode;
  final String? errorMessage;
}

/// Contrato de red. El resto de la app NO sabe nada de Socket.IO:
/// si algún día cambia el protocolo, solo se reemplaza la implementación.
abstract class GameTransport {
  Stream<LinkStatus> get status;
  Stream<ServerMessage> get messages;
  LinkStatus get current;
  bool get isConnected;

  Future<void> connect();
  Future<void> close();

  /// Reintenta ya (p. ej. al volver la red o la app al primer plano).
  void forceReconnect();

  /// Evento con ack y timeout (8 s por defecto).
  Future<Ack> emit(String event, [Map<String, dynamic>? data, Duration? timeout]);

  /// Evento sin ack (se descarta si no hay conexión, para no reenviar datos viejos).
  void fire(String event, [Map<String, dynamic>? data]);
}
