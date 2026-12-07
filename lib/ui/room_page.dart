import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../game/game_controller.dart';
import '../protocol/models.dart';
import '../transport/game_transport.dart';
import 'game_over_view.dart';
import 'game_view.dart';
import 'lobby_view.dart';
import 'widgets/game_widgets.dart';

/// Contenedor: banner de conexión + vista según el estado de la sala.
class RoomPage extends StatefulWidget {
  const RoomPage({super.key, required this.controller});
  final GameController controller;
  @override
  State<RoomPage> createState() => _RoomPageState();
}

class _RoomPageState extends State<RoomPage> {
  GameController get c => widget.controller;
  StreamSubscription<String>? _notices;
  String? _prevState;
  bool _roleDialogPending = false;
  bool _roleDialogOpen = false;
  bool _wasMyTurn = false;

  @override
  void initState() {
    super.initState();
    _notices = c.notices.listen((msg) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 3)));
    });
    c.addListener(_onChange);
  }

  @override
  void dispose() {
    c.removeListener(_onChange);
    _notices?.cancel();
    super.dispose();
  }

  /// Al pasar la sala a "started" en ESTA sesión, muestra tu rol y lo confirma.
  /// (Si reentras a mitad de partida no se repite.)
  void _onChange() {
    // Vibración corta cuando te toca jugar (solo de día y con la partida en curso).
    final g = c.room?.game;
    final myTurn = c.room?.state == 'started' &&
        g != null &&
        g.winner == null &&
        !g.isNight &&
        c.isMyTurn;
    if (myTurn && !_wasMyTurn) HapticFeedback.heavyImpact();
    _wasMyTurn = myTurn;

    final state = c.room?.state;
    if (state != null && state != _prevState) {
      if (state == 'started' && _prevState != null) _roleDialogPending = true;
      _prevState = state;
    }
    if (_roleDialogPending && !_roleDialogOpen && c.me?.role != null && mounted) {
      _roleDialogPending = false;
      _roleDialogOpen = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _showRole());
    }
  }

  Future<void> _showRole() async {
    if (!mounted) return;
    final me = c.me;
    final room = c.room;
    if (me == null || room == null) {
      _roleDialogOpen = false;
      return;
    }
    final mates = [for (final id in me.goblinTeammateIds) room.nameOf(id)];
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Tu rol'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          RoleBadge(me.role, size: 72),
          const SizedBox(height: 8),
          Text(me.isGoblin ? 'Eres un GOBLIN' : 'Eres un HÉROE',
              style: Theme.of(ctx).textTheme.titleLarge),
          if (me.isGoblin && mates.isNotEmpty) Text('Compañeros: ${mates.join(', ')}'),
        ]),
        actions: [
          FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Entendido')),
        ],
      ),
    );
    _roleDialogOpen = false;
    if (!mounted) return;
    await runAction(context, c.acknowledgeRole);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final room = c.room;
        return Scaffold(
          appBar: AppBar(
            title: Text(c.session?.code ?? ''),
            actions: [
              if (c.me?.role != null)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: RoleBadge(c.me?.role, size: 26),
                ),
              IconButton(
                tooltip: 'Salir de la partida',
                icon: const Icon(Icons.logout),
                onPressed: () => _confirmLeave(context),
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
            Expanded(child: room == null ? _loading() : _byState(room)),
          ]),
        );
      },
    );
  }

  Future<void> _confirmLeave(BuildContext context) async {
    final inGame = c.room?.state == 'started' && c.room?.game?.winner == null;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Salir de la partida?'),
        content: Text(inGame
            ? 'Los demás verán que te has desconectado y tendrán que votar para seguir sin ti.'
            : 'Saldrás de la sala.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salir')),
        ],
      ),
    );
    if (ok == true) await c.leaveRoom();
  }

  Widget _loading() => const Center(child: CircularProgressIndicator());

  Widget _byState(RoomState room) {
    final game = room.game;
    if (room.state == 'started' && game != null) {
      final winner = game.winner;
      if (winner != null) return GameOverView(c: c, room: room, winner: winner);
      return GameView(c: c, room: room, game: game);
    }
    return LobbyView(c: c, room: room);
  }
}
