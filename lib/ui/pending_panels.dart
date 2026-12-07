import 'package:material_ui/material_ui.dart';

import '../data/card_catalog.dart';
import '../game/game_controller.dart';
import '../protocol/models.dart';
import '../transport/game_transport.dart';
import 'widgets/game_widgets.dart';

/// Reparto de oro entre jugadores (Robin Hood: robar y repartir).
/// [requireExact]: el total debe ser igual a [maxTotal] (repartir); si no, basta 1..maxTotal.
class AllocationPanel extends StatefulWidget {
  const AllocationPanel({
    super.key,
    required this.title,
    required this.subtitle,
    required this.players,
    required this.maxTotal,
    required this.requireExact,
    required this.confirmLabel,
    required this.onSubmit,
  });

  final String title, subtitle, confirmLabel;
  final List<PlayerState> players;
  final int maxTotal;
  final bool requireExact;
  final Future<Ack> Function(Map<String, int> allocations) onSubmit;

  @override
  State<AllocationPanel> createState() => _AllocationPanelState();
}

class _AllocationPanelState extends State<AllocationPanel> {
  final Map<String, int> _alloc = {};

  int get _total => _alloc.values.fold(0, (a, b) => a + b);

  void _change(String id, int delta) {
    setState(() {
      final v = (_alloc[id] ?? 0) + delta;
      if (v <= 0) {
        _alloc.remove(id);
      } else {
        _alloc[id] = v;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final ok = _total > 0 &&
        (widget.requireExact ? _total == widget.maxTotal : _total <= widget.maxTotal);
    return Card(
      color: Colors.teal.withValues(alpha: 0.14),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.title, style: Theme.of(context).textTheme.titleSmall),
          Text('${widget.subtitle}  ·  asignado: $_total/${widget.maxTotal}',
              style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 6),
          for (final p in widget.players)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: AvatarView(p.avatarId, size: 32),
              title: Text(p.username),
              subtitle: GoldChip(p.gold, size: 14),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                  icon: const Icon(Icons.remove_circle_outline),
                  onPressed: (_alloc[p.id] ?? 0) == 0 ? null : () => _change(p.id, -1),
                ),
                Text('${_alloc[p.id] ?? 0}'),
                IconButton(
                  icon: const Icon(Icons.add_circle_outline),
                  onPressed: _total >= widget.maxTotal ? null : () => _change(p.id, 1),
                ),
              ]),
            ),
          const SizedBox(height: 4),
          FilledButton(
            onPressed: ok
                ? () => runAction(context, () => widget.onSubmit(Map<String, int>.of(_alloc)))
                : null,
            child: Text(widget.confirmLabel),
          ),
        ]),
      ),
    );
  }
}

/// Resolución pendiente de Robin Hood según `game:you.pendingCardResult.kind`.
class RobinHoodPanel extends StatelessWidget {
  const RobinHoodPanel({super.key, required this.c, required this.room, required this.pending});
  final GameController c;
  final RoomState room;
  final PendingCardResult pending;

  @override
  Widget build(BuildContext context) {
    final others = room.living.where((p) => p.id != c.myId).toList();
    if (pending.kind == 'robin-hood-steal') {
      return AllocationPanel(
        key: const ValueKey('rh-steal'),
        title: 'Robin Hood: roba oro',
        subtitle: 'Hasta ${pending.maxSteal ?? 3} de oro entre uno o varios jugadores',
        players: others,
        maxTotal: pending.maxSteal ?? 3,
        requireExact: false,
        confirmLabel: 'Robar',
        onSubmit: c.resolveRobinHoodSteal,
      );
    }
    final give = pending.giveAway ?? 2;
    return AllocationPanel(
      key: const ValueKey('rh-give'),
      title: 'Robin Hood: reparte el oro',
      subtitle: 'Regala $give (a uno, o 1 a cada uno de dos)'
          '${pending.stolenFromUsernames.isEmpty ? '' : ' · robaste a ${pending.stolenFromUsernames.join(', ')}'}',
      players: others,
      maxTotal: give,
      requireExact: true,
      confirmLabel: 'Repartir',
      onSubmit: c.resolveRobinHood,
    );
  }
}

/// Cartas reactivas (Vida extra 5 oro / Rey 7 oro): mientras hay una eliminación
/// pendiente puedes salvar al objetivo (su límite pasa a 4; el Rey además borra sus acusaciones).
/// [cards] = (posición en la mano, id de carta).
class SaveCardPanel extends StatelessWidget {
  const SaveCardPanel({
    super.key,
    required this.c,
    required this.room,
    required this.game,
    required this.cards,
  });
  final GameController c;
  final RoomState room;
  final GameInfo game;
  final List<MapEntry<int, String>> cards;

  @override
  Widget build(BuildContext context) {
    final myGold = c.meInRoom?.gold ?? 0;
    return Card(
      color: Colors.pink.withValues(alpha: 0.14),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.favorite, color: Color(0xFFE91E63)),
            const SizedBox(width: 8),
            Expanded(
              child: Text('Puedes salvar de la eliminación',
                  style: Theme.of(context).textTheme.titleSmall),
            ),
          ]),
          const SizedBox(height: 6),
          for (final e in game.pendingEliminations)
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final card in cards)
                FilledButton.tonal(
                  onPressed: !CardCatalog.of(card.value).affordable(myGold)
                      ? null
                      : () => runAction(context, () => c.saveCard(card.key, e.targetId)),
                  child: Text('Salvar a ${room.nameOf(e.targetId)} con '
                      '${CardCatalog.of(card.value).name} (${CardCatalog.of(card.value).cost} oro)'),
                ),
            ]),
          if (game.pendingEliminations.first.deadlineMs != null)
            _Deadline(game.pendingEliminations.first.deadlineMs!),
          Text('Rey: no se ha visto jugar en capturas; se asume el mismo mensaje que Vida extra.',
              style: Theme.of(context).textTheme.bodySmall),
        ]),
      ),
    );
  }
}

class _Deadline extends StatelessWidget {
  const _Deadline(this.ms);
  final int ms;
  @override
  Widget build(BuildContext context) => StreamBuilder<int>(
        stream: Stream<int>.periodic(const Duration(milliseconds: 500), (i) => i),
        builder: (_, __) {
          final left = ((ms - DateTime.now().millisecondsSinceEpoch) / 1000).ceil();
          return Text(left > 0 ? 'Tiempo para decidir: $left s' : 'Plazo agotado',
              style: Theme.of(context).textTheme.bodySmall);
        },
      );
}
