import 'package:material_ui/material_ui.dart';

import '../../data/card_catalog.dart';
import 'game_widgets.dart';

/// Mano siempre visible abajo, con scroll horizontal. Toca = jugar/seleccionar,
/// mantén pulsada = ver la carta en grande con su descripción.
class HandTray extends StatelessWidget {
  const HandTray({
    super.key,
    required this.hand,
    required this.gold,
    required this.playable,
    required this.selectedIndex,
    required this.onTap,
    required this.onLongPress,
  });

  final List<String> hand;
  final int gold;
  final List<bool> playable;
  final int? selectedIndex;
  final void Function(int index) onTap;
  final void Function(int index) onLongPress;

  static const _cardWidth = 84.0;

  @override
  Widget build(BuildContext context) {
    const height = _cardWidth * CardView.aspect;
    return Material(
      elevation: 10,
      color: Theme.of(context).colorScheme.surfaceContainer,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text('Tu mano · ${hand.length}', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(width: 8),
              Text('(mantén pulsada una carta para verla)',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 10)),
              const Spacer(),
              GoldChip(gold),
            ]),
            const SizedBox(height: 6),
            if (hand.isEmpty)
              const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('No tienes cartas.'))
            else
              SizedBox(
                height: height + 4,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: hand.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, i) {
                    final id = hand[i];
                    final def = CardCatalog.of(id);
                    final cost = def.cost;
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onTap(i),
                      onLongPress: () => onLongPress(i),
                      child: Stack(children: [
                        AbsorbPointer(
                          child: CardView(
                            id,
                            width: _cardWidth,
                            enabled: playable[i],
                            selected: selectedIndex == i,
                          ),
                        ),
                        if (cost != null && cost > 0)
                          Positioned(
                            top: 3,
                            right: 3,
                            child: Container(
                              width: 22,
                              height: 22,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: def.affordable(gold) ? Colors.amber : Colors.red.shade700,
                              ),
                              child: Text('$cost',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: def.affordable(gold) ? Colors.black : Colors.white,
                                  )),
                            ),
                          ),
                      ]),
                    );
                  },
                ),
              ),
          ]),
        ),
      ),
    );
  }
}
