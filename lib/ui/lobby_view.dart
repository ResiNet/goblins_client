import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../assets/game_assets.dart';
import '../game/game_controller.dart';
import '../protocol/models.dart';
import 'widgets/game_widgets.dart';

/// Lobby, cuenta atrás y tutorial.
class LobbyView extends StatelessWidget {
  const LobbyView({super.key, required this.c, required this.room});
  final GameController c;
  final RoomState room;

  @override
  Widget build(BuildContext context) {
    final myId = c.myId;
    final isHost = room.hostId == myId;
    final taken = {for (final p in room.players) if (p.id != myId) p.avatarId};
    final mine = c.meInRoom?.avatarId;

    final missing = (room.minPlayers ?? 0) - room.players.length;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            Text('Código de la sala', style: Theme.of(context).textTheme.bodySmall),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              SelectableText(
                room.code,
                style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: 3),
              ),
              IconButton(
                tooltip: 'Copiar código',
                icon: const Icon(Icons.copy),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: room.code));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Código copiado')),
                  );
                },
              ),
            ]),
            Text(
              missing > 0
                  ? 'Faltan $missing jugador(es) para poder empezar. Pásales el código o que escaneen el QR de la TV.'
                  : 'Ya sois suficientes. El anfitrión puede empezar.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ]),
        ),
      ),
      const SizedBox(height: 8),
      Text('Jugadores (${room.players.length}/${room.maxPlayers ?? '?'})',
          style: Theme.of(context).textTheme.titleMedium),
      for (final p in room.players)
        PlayerTile(player: p, isMe: p.id == myId, isHost: p.id == room.hostId),
      const Divider(height: 28),
      Text('Tu avatar', style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (var n = 1; n <= GameAssets.avatarCount; n++)
          Opacity(
            opacity: taken.contains(n) ? 0.35 : 1,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: taken.contains(n) ? null : () => runAction(context, () => c.selectAvatar(n)),
              child: AvatarView(n, size: 46, selected: mine == n),
            ),
          ),
      ]),
      const Divider(height: 28),
      if (room.state == 'lobby')
        isHost
            ? FilledButton(
                onPressed: () => runAction(context, c.startCountdown),
                child: Text('Empezar partida (mín. ${room.minPlayers ?? '?'} jugadores)'),
              )
            : const Text('Esperando a que el anfitrión (★) empiece la partida…'),
      if (room.state == 'countdown')
        _Countdown(endMs: room.raw['countdownEndsAt'] is num
            ? (room.raw['countdownEndsAt'] as num).toInt()
            : null),
      if (room.state == 'tutorial') ...[
        const Text('Tutorial en curso…'),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => runAction(context, c.skipTutorial),
          child: const Text('Saltar tutorial'),
        ),
      ],
    ]);
  }
}

class _Countdown extends StatelessWidget {
  const _Countdown({required this.endMs});
  final int? endMs;

  @override
  Widget build(BuildContext context) {
    if (endMs == null) return const Text('La partida está a punto de empezar…');
    return StreamBuilder<int>(
      stream: Stream<int>.periodic(const Duration(milliseconds: 500), (i) => i),
      builder: (_, __) {
        final left = ((endMs! - DateTime.now().millisecondsSinceEpoch) / 1000).ceil();
        return Text(left > 0 ? 'Empieza en $left s…' : 'Empezando…',
            style: Theme.of(context).textTheme.titleMedium);
      },
    );
  }
}
