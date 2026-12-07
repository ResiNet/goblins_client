import 'package:material_ui/material_ui.dart';

import '../game/game_controller.dart';
import '../protocol/models.dart';
import 'widgets/game_widgets.dart';

/// Carta "Consejo": quien la jugó convoca la votación; luego se vota por orden.
class VotePanel extends StatelessWidget {
  const VotePanel({super.key, required this.c, required this.room, required this.game});
  final GameController c;
  final RoomState room;
  final GameInfo game;

  @override
  Widget build(BuildContext context) {
    final vote = game.pendingVote;

    if (vote == null && game.hasCouncilPending) {
      final mine = game.councilStarterId == c.myId;
      return Card(
        color: Colors.green.withValues(alpha: 0.12),
        child: ListTile(
          leading: const Icon(Icons.groups),
          title: const Text('Consejo convocado'),
          subtitle: Text(mine
              ? 'Inicia la votación cuando todos estén listos.'
              : '${room.nameOf(game.councilStarterId)} va a iniciar la votación…'),
          trailing: mine
              ? FilledButton(
                  onPressed: () => runAction(context, c.startVote),
                  child: const Text('Iniciar'),
                )
              : null,
        ),
      );
    }
    if (vote == null) return const SizedBox.shrink();

    final current = vote.currentVoterId;
    final myTurn = current == c.myId;
    return Card(
      color: Colors.green.withValues(alpha: 0.12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Votación del Consejo', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final id in vote.order)
              Chip(
                avatar: Icon(
                  vote.votes.containsKey(id)
                      ? Icons.check_circle
                      : (id == current ? Icons.how_to_vote : Icons.radio_button_unchecked),
                  size: 18,
                ),
                label: Text(room.nameOf(id)),
              ),
          ]),
          const SizedBox(height: 8),
          if (myTurn) ...[
            const Text('Tu voto: ¿quién recibe las acusaciones?'),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final p in room.living)
                FilledButton.tonal(
                  onPressed: () => runAction(context, () => c.castVote(p.id)),
                  child: Text(p.username),
                ),
            ]),
          ] else
            Text(current == null
                ? 'Contando votos…'
                : 'Esperando el voto de ${room.nameOf(current)}'),
        ]),
      ),
    );
  }
}

/// Carta "Robar": ves 2 cartas, te quedas con una y la otra va a un jugador.
class DrawPanel extends StatefulWidget {
  const DrawPanel({super.key, required this.c, required this.room, required this.pending});
  final GameController c;
  final RoomState room;
  final PendingCardResult pending;

  @override
  State<DrawPanel> createState() => _DrawPanelState();
}

class _DrawPanelState extends State<DrawPanel> {
  int? _keep;
  String? _recipient;

  @override
  Widget build(BuildContext context) {
    final cards = widget.pending.cards;
    // Regla de la carta: la otra se da a un jugador con 3 cartas o menos.
    final eligible = widget.room.living.where((p) => p.handCount <= 3).toList();
    final players = eligible.isEmpty ? widget.room.living : eligible;
    return Card(
      color: Colors.blue.withValues(alpha: 0.12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Has robado ${cards.length} cartas', style: Theme.of(context).textTheme.titleSmall),
          const Text('Toca la que te quedas; la otra va a un jugador con 3 cartas o menos.'),
          const SizedBox(height: 8),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (var i = 0; i < cards.length; i++)
              CardView(cards[i], selected: _keep == i, onTap: () => setState(() => _keep = i)),
          ]),
          const SizedBox(height: 8),
          DropdownButton<String>(
            isExpanded: true,
            hint: const Text('¿A quién das la otra carta?'),
            value: _recipient,
            items: [
              for (final p in players)
                DropdownMenuItem(
                  value: p.id,
                  child: Text('${p.username}${p.id == widget.c.myId ? ' (tú)' : ''}'),
                ),
            ],
            onChanged: (v) => setState(() => _recipient = v),
          ),
          const SizedBox(height: 4),
          FilledButton(
            onPressed: _keep == null || _recipient == null
                ? null
                : () => runAction(context, () => widget.c.resolveDraw(_keep!, _recipient!)),
            child: const Text('Confirmar'),
          ),
        ]),
      ),
    );
  }
}
