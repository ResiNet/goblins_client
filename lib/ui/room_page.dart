import 'package:material_ui/material_ui.dart';

import '../game/game_controller.dart';
import '../protocol/models.dart';
import '../transport/game_transport.dart';

class RoomPage extends StatelessWidget {
  const RoomPage({super.key, required this.controller});
  final GameController controller;

  GameController get c => controller;

  void _report(BuildContext context, Ack ack) {
    if (!ack.ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ack.errorMessage ?? ack.errorCode ?? 'Error')),
      );
    }
  }

  Future<void> _play(BuildContext context, int index, RoomState room) async {
    final target = await showDialog<String?>(
      context: context,
      builder: (ctx) => SimpleDialog(title: const Text('Objetivo'), children: [
        SimpleDialogOption(
          onPressed: () => Navigator.pop(ctx, null),
          child: const Text('Sin objetivo'),
        ),
        for (final p in room.players.where((p) => !p.eliminated))
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, p.id),
            child: Text(p.username),
          ),
      ]),
    );
    if (!context.mounted) return;
    _report(context, await c.playCard(index, target));
  }

  @override
  Widget build(BuildContext context) {
    final room = c.room;
    return Scaffold(
      appBar: AppBar(
        title: Text(c.session?.code ?? ''),
        actions: [
          IconButton(
            tooltip: 'Olvidar partida en este dispositivo',
            icon: const Icon(Icons.logout),
            onPressed: () => c.forgetSession(),
          ),
        ],
      ),
      body: Column(children: [
        if (c.link != LinkStatus.connected)
          Material(
            color: Colors.amber.shade800,
            child: const Column(children: [
              LinearProgressIndicator(),
              Padding(
                padding: EdgeInsets.all(8),
                child: Text('Sin conexión — reconectando a tu partida…'),
              ),
            ]),
          ),
        Expanded(
          child: room == null
              ? const Center(child: CircularProgressIndicator())
              : _body(context, room),
        ),
      ]),
    );
  }

  Widget _body(BuildContext context, RoomState room) {
    final myId = c.session?.playerId;
    final game = room.game;
    final me = c.me;
    final isHost = room.hostId == myId;
    final myTurn = game?.activePlayerId == myId;

    return ListView(padding: const EdgeInsets.all(16), children: [
      Text(
        'Estado: ${room.state}'
        '${game != null ? '  ·  ${game.phase ?? ''} día ${game.day ?? '-'}' : ''}',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      if (game != null)
        Text('Turno de: ${room.player(game.activePlayerId)?.username ?? '-'}'
            ' (${game.turnStep ?? '-'})'),
      const SizedBox(height: 12),
      for (final p in room.players)
        ListTile(
          dense: true,
          leading: Icon(
            Icons.circle,
            size: 14,
            color: p.eliminated
                ? Colors.grey
                : (p.connected ? Colors.greenAccent : Colors.redAccent),
          ),
          title: Text('${p.username}${p.id == myId ? ' (tú)' : ''}'
              '${p.id == room.hostId ? ' ★' : ''}'),
          subtitle: Text(p.eliminated
              ? 'Eliminado${p.revealedRole != null ? ' · ${p.revealedRole}' : ''}'
              : (p.connected ? 'oro ${p.gold} · cartas ${p.handCount}' : 'desconectado')),
        ),
      const Divider(),
      if (room.state == 'lobby' && isHost)
        FilledButton(
          onPressed: () async => _report(context, await c.startCountdown()),
          child: Text('Empezar (mín. ${room.minPlayers ?? '?'} jugadores)'),
        ),
      if (room.state == 'tutorial')
        OutlinedButton(
          onPressed: () async => _report(context, await c.skipTutorial()),
          child: const Text('Saltar tutorial'),
        ),
      if (room.state == 'started' && me != null) ...[
        Text('Tu rol: ${me.role ?? '?'}', style: Theme.of(context).textTheme.titleMedium),
        Wrap(spacing: 8, children: [
          for (var i = 0; i < me.hand.length; i++)
            ActionChip(
              label: Text(me.hand[i]),
              onPressed: myTurn ? () => _play(context, i, room) : null,
            ),
        ]),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () async => _report(context, await c.acknowledgeRole()),
          child: const Text('Entendido (rol)'),
        ),
        if (myTurn)
          FilledButton(
            onPressed: () async => _report(context, await c.endTurn()),
            child: const Text('Terminar turno'),
          ),
        if (room.anyDisconnected)
          TextButton(
            onPressed: () async => _report(context, await c.voteKickDisconnected()),
            child: const Text('Votar expulsión del jugador desconectado'),
          ),
      ],
      if (c.gameLog.isNotEmpty) ...[
        const Divider(),
        Text('Registro', style: Theme.of(context).textTheme.titleSmall),
        for (final line in c.gameLog.reversed.take(8)) Text('• $line'),
      ],
    ]);
  }
}
