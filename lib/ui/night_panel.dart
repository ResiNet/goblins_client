import 'package:material_ui/material_ui.dart';

import '../game/game_controller.dart';
import '../game/trivia_bank.dart';
import '../protocol/models.dart';
import 'widgets/game_widgets.dart';

/// Noche: los goblins eligen objetivos y confirman; los demás responden trivia.
class NightPanel extends StatelessWidget {
  const NightPanel({super.key, required this.c, required this.room, required this.game});
  final GameController c;
  final RoomState room;
  final GameInfo game;

  @override
  Widget build(BuildContext context) {
    final night = game.night;
    final isGoblin = c.me?.isGoblin == true;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Card(
        child: ListTile(
          leading: const Icon(Icons.nightlight),
          title: Text('Noche ${night?.number ?? ''}'),
          subtitle: Text(night == null
              ? ''
              : 'Listos: ${night.readyCount}/${night.totalCount}'
                  '${night.goblinsSubmitted ? ' · los goblins ya eligieron' : ''}'),
        ),
      ),
      if (isGoblin) _GoblinNight(c: c, room: room) else _HeroNight(c: c),
    ]);
  }
}

class _GoblinNight extends StatelessWidget {
  const _GoblinNight({required this.c, required this.room});
  final GameController c;
  final RoomState room;

  @override
  Widget build(BuildContext context) {
    final ns = c.nightState;
    if (ns == null) {
      return const Card(
        child: Padding(padding: EdgeInsets.all(16), child: Text('Cargando estado de la noche…')),
      );
    }
    final teammates = c.me?.goblinTeammateIds ?? const <String>[];
    final targets = room.living.where((p) => p.id != c.myId).toList();

    Future<void> change(String id, int delta) async {
      final next = Map<String, int>.from(ns.mySelection);
      final v = (next[id] ?? 0) + delta;
      if (v <= 0) {
        next.remove(id);
      } else {
        next[id] = v;
      }
      await runAction(context, () => c.updateNightSelection(next));
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Elegid a quién acusar esta noche', style: Theme.of(context).textTheme.titleSmall),
          Text(
            'Reparte hasta ${ns.allowance} acusación(es) · elegidas: ${ns.mySelectedTotal}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          for (final p in targets)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: AvatarView(p.avatarId, size: 34),
              title: Text('${p.username}${teammates.contains(p.id) ? ' (compañero)' : ''}'),
              subtitle: Builder(builder: (_) {
                final picks = <String>[
                  for (final e in ns.allSelections.entries)
                    if (e.key != c.myId && (e.value[p.id] ?? 0) > 0)
                      '${room.nameOf(e.key)} ×${e.value[p.id]}'
                ];
                return picks.isEmpty ? const SizedBox.shrink() : Text('Propuesto por: ${picks.join(', ')}');
              }),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                  icon: const Icon(Icons.remove_circle_outline),
                  onPressed: ns.submitted || (ns.mySelection[p.id] ?? 0) == 0
                      ? null
                      : () => change(p.id, -1),
                ),
                Text('${ns.mySelection[p.id] ?? 0}'),
                IconButton(
                  icon: const Icon(Icons.add_circle_outline),
                  onPressed: ns.submitted || ns.mySelectedTotal >= ns.allowance
                      ? null
                      : () => change(p.id, 1),
                ),
              ]),
            ),
          const SizedBox(height: 4),
          if (ns.allHeroesCloaked)
            const Text('Todos los héroes tienen Capa: nadie puede ser acusado.'),
          Text(
            ns.submitted
                ? 'Elección enviada. Esperando al resto…'
                : (ns.unanimous
                    ? 'Los goblins coinciden: podéis confirmar.'
                    : 'Las elecciones aún no coinciden entre los goblins.'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            FilledButton(
              onPressed: ns.submitted ? null : () => runAction(context, c.submitNight),
              child: Text(ns.mySelectedTotal == 0 ? 'Confirmar sin acusar' : 'Confirmar elección'),
            ),
            if (ns.canOverrideAfk && !ns.submitted)
              OutlinedButton(
                onPressed: () => runAction(context, () => c.submitNight(overrideAfk: true)),
                child: const Text('Continuar sin esperar al AFK'),
              ),
          ]),
        ]),
      ),
    );
  }
}

class _HeroNight extends StatefulWidget {
  const _HeroNight({required this.c});
  final GameController c;
  @override
  State<_HeroNight> createState() => _HeroNightState();
}

class _HeroNightState extends State<_HeroNight> {
  TriviaQuestion? _q;
  String? _feedback;

  GameController get c => widget.c;

  @override
  void initState() {
    super.initState();
    if (!c.trivia.isEmpty) _q = c.trivia.next();
  }

  Future<void> _answer(bool correct) async {
    final messenger = ScaffoldMessenger.of(context);
    final ack = await c.answerTrivia(correct);
    if (!mounted) return;
    if (!ack.ok) {
      messenger.showSnackBar(SnackBar(content: Text(ack.errorMessage ?? 'Error')));
    }
    setState(() {
      _feedback = correct ? '¡Correcto!' : 'Incorrecto';
      _q = c.trivia.isEmpty ? null : c.trivia.next();
    });
  }

  @override
  Widget build(BuildContext context) {
    final q = _q;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Los goblins están eligiendo…', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          if (q == null) ...[
            const Text('No hay preguntas de trivia cargadas (assets/data/trivia.json).'),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => _answer(false),
              child: const Text('Omitir trivia (cuenta como fallo)'),
            ),
          ] else ...[
            Text(q.q, style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 8),
            for (var i = 0; i < q.options.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: OutlinedButton(
                  onPressed: () => _answer(i == q.answer),
                  child: Text(q.options[i]),
                ),
              ),
          ],
          if (_feedback != null)
            Padding(padding: const EdgeInsets.only(top: 8), child: Text(_feedback!)),
        ]),
      ),
    );
  }
}
