import 'package:material_ui/material_ui.dart';

import '../game/game_controller.dart';
import '../protocol/models.dart';
import 'widgets/game_widgets.dart';

/// Pantalla final: ganador, motivo y roles revelados.
class GameOverView extends StatelessWidget {
  const GameOverView({super.key, required this.c, required this.room, required this.winner});
  final GameController c;
  final RoomState room;
  final WinnerInfo winner;

  @override
  Widget build(BuildContext context) {
    final goblins = winner.winner == 'goblin';
    final myRole = c.me?.role;
    final won = myRole != null && (myRole == 'goblin') == goblins;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Center(child: RoleBadge(winner.winner, size: 72)),
      const SizedBox(height: 8),
      Text(
        goblins ? '¡Ganan los Goblins!' : '¡Ganan los Héroes!',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      if (winner.reason != null)
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text(winner.reason!, textAlign: TextAlign.center),
        ),
      if (myRole != null)
        Text(won ? 'Tu equipo ha ganado 🎉' : 'Tu equipo ha perdido',
            textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
      const Divider(height: 28),
      for (final p in room.players)
        PlayerTile(player: p, isMe: p.id == c.myId, isHost: p.id == room.hostId),
      const SizedBox(height: 16),
      if (room.hostId == c.myId)
        FilledButton(
          onPressed: () => runAction(context, c.backToLobby),
          child: const Text('Volver al lobby (revancha)'),
        )
      else
        const Text('El anfitrión (★) puede volver al lobby para jugar otra vez.',
            textAlign: TextAlign.center),
      const SizedBox(height: 8),
      OutlinedButton(
        onPressed: () => c.leaveRoom(),
        child: const Text('Salir de la sala'),
      ),
    ]);
  }
}
