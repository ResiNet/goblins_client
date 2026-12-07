import 'package:flutter_test/flutter_test.dart';
import 'package:goblins_client/game/game_controller.dart';
import 'package:goblins_client/session/session_store.dart';
import 'package:goblins_client/transport/game_transport.dart';
import 'package:goblins_client/transport/mock_transport.dart';

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  test('hace room:rejoin cada vez que el enlace vuelve', () async {
    final t = MockTransport();
    final store = MemorySessionStore();
    await store.save(const SavedSession(code: 'AAAA-BBBB', playerId: 'p1', username: 'u'));
    final c = GameController(
        transport: t, store: store, activityInterval: const Duration(hours: 1));
    await c.init();

    t.simulate(LinkStatus.connected);
    await settle();
    int rejoins() => t.sent.where((m) => m.event == 'room:rejoin').length;
    expect(rejoins(), 1);
    expect(t.sent.firstWhere((m) => m.event == 'room:rejoin').data['playerId'], 'p1');

    // caída y vuelta
    t.simulate(LinkStatus.reconnecting);
    t.simulate(LinkStatus.connected);
    await settle();
    expect(rejoins(), 2);
    c.dispose();
  });

  test('si la sala ya no existe, olvida la sesión', () async {
    final t = MockTransport()
      ..onEmit = (e, d) => e == 'room:rejoin'
          ? Ack.failure('ROOM_NOT_FOUND', 'No game found')
          : const Ack(ok: true);
    final store = MemorySessionStore();
    await store.save(const SavedSession(code: 'X', playerId: 'p', username: 'u'));
    final c = GameController(transport: t, store: store);
    await c.init();
    t.simulate(LinkStatus.connected);
    await settle();
    expect(c.session, isNull);
    expect(await store.load(), isNull);
    c.dispose();
  });

  test('Revelar guarda el rol visto por usuario (solo en tu cliente)', () async {
    final t = MockTransport();
    final c = GameController(
        transport: t, store: MemorySessionStore(), activityInterval: const Duration(hours: 1));
    await c.init();
    t.push('game:cardResult', {'kind': 'revealed-role', 'role': 'goblin', 'targetUsername': 'ana'});
    await settle();
    expect(c.seenRoles['ana'], 'goblin');
    expect(c.privateNotes.single, contains('GOBLIN'));
    c.dispose();
  });
}
