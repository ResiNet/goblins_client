import 'package:material_ui/material_ui.dart';

import '../game/game_controller.dart';
import '../protocol/models.dart';
import 'widgets/game_widgets.dart';

/// Turno de día: paso 1 "mesa común" (tomar/aportar oro) y paso 2 "gambit"
/// (jugar cartas y terminar el turno).
class DayPanel extends StatelessWidget {
  const DayPanel({super.key, required this.c, required this.room, required this.game});
  final GameController c;
  final RoomState room;
  final GameInfo game;

  Future<void> _customAmount(BuildContext context) async {
    final ctrl = TextEditingController();
    final value = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cantidad'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(signed: true),
          decoration: const InputDecoration(
            helperText: 'Positivo = tomar del bote · negativo = aportar',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, int.tryParse(ctrl.text.trim())),
            child: const Text('Enviar'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (value == null || !context.mounted) return;
    await runAction(context, () => c.commonwealthAction(value));
  }

  @override
  Widget build(BuildContext context) {
    // Quién juega y el botón "Terminar turno" están en la franja fija superior.
    // Aquí solo queda la elección de oro de la mesa común, en tu turno.
    if (!c.isMyTurn || game.turnStep != 'commonwealth') return const SizedBox.shrink();
    final pot = game.commonwealth ?? 0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('Mesa común', style: Theme.of(context).textTheme.titleSmall),
            const Spacer(),
            const Text('Bote '),
            GoldChip(pot),
          ]),
          const SizedBox(height: 4),
          Text('Toma oro del bote, no tomes nada o aporta. El servidor valida los límites.',
              style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final n in const [1, 2, 3, 4])
              FilledButton.tonal(
                onPressed:
                    n <= pot ? () => runAction(context, () => c.commonwealthAction(n)) : null,
                child: Text('Tomar $n'),
              ),
            OutlinedButton(
              onPressed: () => runAction(context, () => c.commonwealthAction(0)),
              child: const Text('No tomar'),
            ),
            OutlinedButton(
              onPressed: () => runAction(context, () => c.commonwealthAction(-2)),
              child: const Text('Aportar 2'),
            ),
            TextButton(
              onPressed: () => _customAmount(context),
              child: const Text('Otra cantidad…'),
            ),
          ]),
        ]),
      ),
    );
  }
}
