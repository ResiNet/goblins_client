import 'package:material_ui/material_ui.dart';

import '../../assets/game_assets.dart';
import '../../data/card_catalog.dart';
import '../../protocol/models.dart';
import '../../transport/game_transport.dart';

/// Carta de la mano / del robo. Usa assets/cards/<id>.(webp|png|jpg) si existe.
/// Las imágenes reales son 820×1113 con esquinas transparentes.
class CardView extends StatelessWidget {
  const CardView(
    this.cardId, {
    super.key,
    this.width = 100,
    this.onTap,
    this.enabled = true,
    this.selected = false,
    this.faceDown = false,
  });

  /// Alto/ancho de las cartas reales.
  static const aspect = 1113 / 820;

  final String cardId;
  final double width;
  final VoidCallback? onTap;
  final bool enabled, selected, faceDown;

  @override
  Widget build(BuildContext context) {
    final def = CardCatalog.of(cardId);
    final height = width * aspect;
    final radius = BorderRadius.circular(width * 0.055);
    final base = faceDown ? GameAssets.cardBack : GameAssets.card(cardId);
    final hasImage = GameAssets.find(base) != null;

    final face = SafeAsset(
      base,
      width: width,
      height: height,
      fit: BoxFit.contain,
      fallback: (_) => Container(
        color: faceDown ? const Color(0xFF37474F) : def.color.withValues(alpha: 0.22),
        padding: const EdgeInsets.all(6),
        child: faceDown
            ? const Center(child: Icon(Icons.help_outline, size: 32))
            : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(def.icon, color: def.color, size: width * 0.38),
                const SizedBox(height: 6),
                Text(def.name,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                if (def.costLabel.isNotEmpty)
                  Text(def.costLabel, style: const TextStyle(fontSize: 10)),
              ]),
      ),
    );

    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Tooltip(
        message: faceDown
            ? 'Carta'
            : '${def.name}${def.costLabel.isEmpty ? '' : ' · ${def.costLabel}'}\n${def.desc}',
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: radius,
          child: Container(
            width: width,
            height: height,
            clipBehavior: hasImage ? Clip.none : Clip.antiAlias,
            decoration: hasImage
                ? null
                : BoxDecoration(
                    borderRadius: radius,
                    border: Border.all(color: def.color, width: 1.5),
                  ),
            foregroundDecoration: selected
                ? BoxDecoration(
                    borderRadius: radius,
                    border: Border.all(color: Colors.amber, width: 3),
                  )
                : null,
            child: face,
          ),
        ),
      ),
    );
  }
}

/// Avatar de jugador. Usa assets/avatars/<n>.png si existe.
class AvatarView extends StatelessWidget {
  const AvatarView(this.avatarId, {super.key, this.size = 40, this.selected = false});
  final int avatarId;
  final double size;
  final bool selected;

  static const _palette = [
    Color(0xFF5E8F4F), Color(0xFF3F7CAC), Color(0xFFD9534F), Color(0xFFC9A227),
    Color(0xFF7E57C2), Color(0xFF00897B), Color(0xFFEF6C00), Color(0xFF6D4C41),
  ];

  @override
  Widget build(BuildContext context) {
    final color = _palette[avatarId.abs() % _palette.length];
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: selected ? Colors.amber : Colors.transparent, width: 3),
      ),
      child: SafeAsset(
        GameAssets.avatar(avatarId),
        width: size,
        height: size,
        fallback: (_) => Container(
          color: color,
          alignment: Alignment.center,
          child: Text('$avatarId',
              style: TextStyle(fontSize: size * 0.4, fontWeight: FontWeight.bold)),
        ),
      ),
    );
  }
}

/// Moneda + cantidad. Usa assets/coins/gold.png si existe.
class GoldChip extends StatelessWidget {
  const GoldChip(this.amount, {super.key, this.size = 18});
  final int amount;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      SizedBox(
        width: size,
        height: size,
        child: SafeAsset(
          GameAssets.goldCoin,
          fit: BoxFit.contain,
          fallback: (_) => Icon(Icons.paid, size: size, color: const Color(0xFFFFC107)),
        ),
      ),
      const SizedBox(width: 4),
      Text('$amount', style: const TextStyle(fontWeight: FontWeight.w600)),
    ]);
  }
}

/// Insignia de rol (hero / goblin).
class RoleBadge extends StatelessWidget {
  const RoleBadge(this.role, {super.key, this.size = 28});
  final String? role;
  final double size;

  @override
  Widget build(BuildContext context) {
    final goblin = role == 'goblin';
    return SizedBox(
      width: size,
      height: size,
      child: SafeAsset(
        GameAssets.role(role ?? 'unknown'),
        fit: BoxFit.contain,
        fallback: (_) => Icon(
          goblin ? Icons.warning_amber : Icons.shield,
          size: size,
          color: goblin ? const Color(0xFF7CB342) : const Color(0xFF42A5F5),
        ),
      ),
    );
  }
}

/// Fila de jugador con avatar, oro, acusaciones y estados.
class PlayerTile extends StatelessWidget {
  const PlayerTile({
    super.key,
    required this.player,
    this.isMe = false,
    this.isActive = false,
    this.isHost = false,
    this.isTeammate = false,
    this.isLinked = false,
    this.voteCount = 0,
    this.knownRole,
    this.knownRolePrivate = false,
    this.pendingElimination = false,
    this.selected = false,
    this.onTap,
    this.trailing,
  });

  final PlayerState player;
  final int voteCount; // votos recibidos en la votación del Consejo en curso
  final String? knownRole; // 'hero' | 'goblin' si se conoce (público o visto por ti)
  final bool knownRolePrivate; // true = lo has visto tú con Revelar (nadie más lo sabe)
  final bool isMe, isActive, isHost, isTeammate, isLinked, pendingElimination, selected;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = player;
    final dot = p.eliminated
        ? Colors.grey
        : (p.connected ? Colors.greenAccent : Colors.redAccent);
    final tags = <String>[
      if (isMe) 'tú',
      if (isHost) '★',
      if (isTeammate) 'compañero goblin',
      if (p.botControlled) 'bot',
      if (!p.connected && !p.eliminated) 'desconectado',
      if (isLinked) 'enlazado',
      if (p.cloaked) 'capa',
      if (p.shields > 0) 'escudo ×${p.shields}',
    ];
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 3),
      color: selected
          ? Colors.amber.withValues(alpha: 0.18)
          : (isActive ? Colors.green.withValues(alpha: 0.14) : null),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(children: [
            Stack(clipBehavior: Clip.none, children: [
              Opacity(opacity: p.eliminated ? 0.4 : 1, child: AvatarView(p.avatarId, size: 44)),
              Positioned(
                right: -2,
                bottom: -2,
                child: Icon(Icons.circle, size: 13, color: dot),
              ),
            ]),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(
                    child: Text(
                      p.username,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        decoration: p.eliminated ? TextDecoration.lineThrough : null,
                      ),
                    ),
                  ),
                  if (knownRole != null) ...[
                    const SizedBox(width: 6),
                    Tooltip(
                      message: knownRolePrivate
                          ? 'Rol visto por ti con Revelar (solo tú lo sabes)'
                          : 'Rol revelado públicamente',
                      child: RoleBadge(knownRole, size: 20),
                    ),
                    if (knownRolePrivate)
                      const Padding(
                        padding: EdgeInsets.only(left: 2),
                        child: Icon(Icons.visibility, size: 13),
                      ),
                  ],
                ]),
                if (tags.isNotEmpty)
                  Text(tags.join(' · '), style: Theme.of(context).textTheme.bodySmall),
                if (p.eliminated)
                  Text('Eliminado${p.revealedRole != null ? ' · ${p.revealedRole}' : ''}',
                      style: Theme.of(context).textTheme.bodySmall)
                else
                  Row(children: [
                    GoldChip(p.gold),
                    const SizedBox(width: 12),
                    const Icon(Icons.style, size: 14),
                    Text(' ${p.handCount}'),
                    const SizedBox(width: 12),
                    Icon(Icons.report,
                        size: 14,
                        color: p.accusations >= p.eliminationThreshold - 1
                            ? Colors.redAccent
                            : null),
                    Text(' ${p.accusations}/${p.eliminationThreshold}'),
                  ]),
                if (pendingElimination)
                  const Text('⚠ eliminación pendiente',
                      style: TextStyle(color: Colors.redAccent, fontSize: 12)),
              ]),
            ),
            if (voteCount > 0)
              Container(
                margin: const EdgeInsets.only(right: 6),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text('x$voteCount',
                    style: const TextStyle(
                        color: Colors.black, fontWeight: FontWeight.w800, fontSize: 15)),
              ),
            if (isActive) const Icon(Icons.play_arrow, color: Colors.greenAccent),
            if (trailing != null) trailing!,
          ]),
        ),
      ),
    );
  }
}

/// Tarjeta del Dragón (si hay uno en juego).
class DragonTile extends StatelessWidget {
  const DragonTile(this.dragon, {super.key, this.onTap, this.selected = false});
  final DragonState dragon;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 3),
      color: selected ? Colors.amber.withValues(alpha: 0.18) : null,
      child: ListTile(
        onTap: onTap,
        dense: true,
        leading: SizedBox(
          width: 40,
          height: 40,
          child: SafeAsset(
            GameAssets.dragon,
            fit: BoxFit.contain,
            fallback: (_) =>
                const Icon(Icons.local_fire_department, color: Color(0xFFEF6C00), size: 32),
          ),
        ),
        title: const Text('Dragón'),
        subtitle: Row(children: [
          GoldChip(dragon.gold),
          const SizedBox(width: 12),
          const Icon(Icons.report, size: 14),
          Text(' ${dragon.accusations}/${dragon.eliminationThreshold}'),
        ]),
      ),
    );
  }
}

/// Selector de jugador reutilizable. Devuelve [PickResult] o null si se cancela.
class PickResult {
  const PickResult(this.id);
  final String? id; // null = "sin objetivo"
}

Future<PickResult?> pickPlayer(
  BuildContext context, {
  required String title,
  required List<PlayerState> players,
  DragonState? dragon,
  bool allowNone = false,
}) {
  return showDialog<PickResult>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: Text(title),
      children: [
        if (allowNone)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, const PickResult(null)),
            child: const Text('Sin objetivo'),
          ),
        for (final p in players)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, PickResult(p.id)),
            child: Row(children: [
              AvatarView(p.avatarId, size: 28),
              const SizedBox(width: 10),
              Text(p.username),
            ]),
          ),
        if (dragon != null)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, const PickResult(dragonTargetId)),
            child: const Row(children: [
              Icon(Icons.local_fire_department, color: Color(0xFFEF6C00)),
              SizedBox(width: 10),
              Text('Dragón'),
            ]),
          ),
      ],
    ),
  );
}

/// Ejecuta una acción y muestra un SnackBar si el servidor devuelve error.
/// El messenger se obtiene ANTES del await para no usar context tras un gap async.
Future<void> runAction(BuildContext context, Future<Ack> Function() action) async {
  final messenger = ScaffoldMessenger.of(context);
  final ack = await action();
  if (!ack.ok) {
    messenger.showSnackBar(
      SnackBar(content: Text(ack.errorMessage ?? ack.errorCode ?? 'Error')),
    );
  }
}

/// Cuenta atrás en segundos hasta [deadlineMs] (milisegundos desde epoch).
class CountdownText extends StatelessWidget {
  const CountdownText(this.deadlineMs, {super.key, this.style});
  final int deadlineMs;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => StreamBuilder<int>(
        stream: Stream<int>.periodic(const Duration(milliseconds: 500), (i) => i),
        builder: (_, __) {
          final left = ((deadlineMs - DateTime.now().millisecondsSinceEpoch) / 1000).ceil();
          return Text('${left > 0 ? left : 0} s', style: style);
        },
      );
}

/// Franja fija superior: dice de quién es el turno y qué hacer ahora.
class StatusBanner extends StatelessWidget {
  const StatusBanner({
    super.key,
    required this.icon,
    required this.title,
    required this.color,
    this.subtitle,
    this.deadlineMs,
    this.actions = const [],
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Color color;
  final int? deadlineMs;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(children: [
          Icon(icon, color: Colors.white),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  style: const TextStyle(
                      color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
              if (subtitle != null)
                Text(subtitle!,
                    style: const TextStyle(color: Colors.white70, fontSize: 13)),
            ]),
          ),
          if (deadlineMs != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: CountdownText(deadlineMs!,
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
            ),
          ...actions,
        ]),
      ),
    );
  }
}
