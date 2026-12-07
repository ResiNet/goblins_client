import 'package:material_ui/material_ui.dart';

import '../../data/card_catalog.dart';
import 'game_widgets.dart';

/// Carta en grande con nombre, coste y descripción. [note] explica por qué no se puede jugar.
Future<void> showCardInfo(BuildContext context, String cardId, {String? note}) {
  final def = CardCatalog.of(cardId);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          CardView(cardId, width: 190),
          const SizedBox(height: 12),
          Text(def.name, style: Theme.of(ctx).textTheme.headlineSmall),
          if (def.costLabel.isNotEmpty)
            Text(def.costLabel, style: Theme.of(ctx).textTheme.titleSmall),
          const SizedBox(height: 8),
          Text(def.desc, textAlign: TextAlign.center),
          if (note != null)
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(children: [
                const Icon(Icons.info_outline, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text(note)),
              ]),
            ),
          const SizedBox(height: 12),
          FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar')),
        ]),
      ),
    ),
  );
}

/// Confirmación antes de jugar: evita errores de dedo con cartas caras o irreversibles.
Future<bool> confirmPlay(
  BuildContext context, {
  required String cardId,
  required int gold,
  String? targetName,
  String? secondName,
}) async {
  final def = CardCatalog.of(cardId);
  final cost = (def.cost != null && def.cost! > 0) ? def.cost! : 0;
  final ok = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            CardView(cardId, width: 80),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('¿Jugar ${def.name}?', style: Theme.of(ctx).textTheme.titleMedium),
                if (targetName != null)
                  Text(secondName == null
                      ? 'Objetivo: $targetName'
                      : 'Enlazar: $targetName ↔ $secondName'),
                if (def.costLabel.isNotEmpty)
                  Text('${def.costLabel}${cost > 0 ? ' · te quedarán ${gold - cost}' : ''}'),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Jugar'),
              ),
            ),
          ]),
        ]),
      ),
    ),
  );
  return ok == true;
}
