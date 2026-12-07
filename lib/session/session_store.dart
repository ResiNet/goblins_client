import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Lo mínimo para volver a una partida: sala + identidad de jugador.
/// (La web lo guarda en sessionStorage, que es por pestaña; en el móvil
/// lo guardamos de forma persistente y segura.)
class SavedSession {
  const SavedSession({required this.code, required this.playerId, required this.username});
  final String code;
  final String playerId;
  final String username;
}

abstract class SessionStore {
  Future<SavedSession?> load();
  Future<void> save(SavedSession s);
  Future<void> clear();

  /// Último nombre usado (se recuerda aunque salgas de la partida).
  Future<String?> loadLastUsername();
  Future<void> saveLastUsername(String name);
}

class SecureSessionStore implements SessionStore {
  static const _kCode = 'gg.code', _kId = 'gg.playerId', _kName = 'gg.username';
  static const _kLast = 'gg.lastUsername';
  final _s = const FlutterSecureStorage();

  @override
  Future<SavedSession?> load() async {
    final code = await _s.read(key: _kCode);
    final id = await _s.read(key: _kId);
    final name = await _s.read(key: _kName);
    if (code == null || id == null) return null;
    return SavedSession(code: code, playerId: id, username: name ?? '');
  }

  @override
  Future<void> save(SavedSession s) async {
    await _s.write(key: _kCode, value: s.code);
    await _s.write(key: _kId, value: s.playerId);
    await _s.write(key: _kName, value: s.username);
  }

  @override
  Future<String?> loadLastUsername() => _s.read(key: _kLast);

  @override
  Future<void> saveLastUsername(String name) => _s.write(key: _kLast, value: name);

  @override
  Future<void> clear() async {
    await _s.delete(key: _kCode);
    await _s.delete(key: _kId);
    await _s.delete(key: _kName);
  }
}

class MemorySessionStore implements SessionStore {
  SavedSession? _v;
  String? _last;

  @override
  Future<String?> loadLastUsername() async => _last;
  @override
  Future<void> saveLastUsername(String name) async => _last = name;
  @override
  Future<SavedSession?> load() async => _v;
  @override
  Future<void> save(SavedSession s) async => _v = s;
  @override
  Future<void> clear() async => _v = null;
}
