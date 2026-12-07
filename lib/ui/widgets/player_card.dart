import 'package:material_ui/material_ui.dart';

import '../../protocol/models.dart';
import 'game_widgets.dart';

/// Tarjeta compacta de jugador para la mesa (se colocan en 2-3 columnas).
/// Muestra oro, cartas, acusaciones como puntos y estados con iconos.
class PlayerCard extends StatelessWidget {
  const PlayerCard({
    super.key,
    required this.player,
    required this.width,
    this.isMe = false,
    this.isActive = false,
    this.isHost = false,
    this.isTeammate = false,
    this.isLinked = false,
    this.pendingElimination = false,
    this.voteCount = 0,
    this.knownRole,
    this.knownRolePrivate = false,
    this.targetable = false,
    this.selected = false,
    this.onTap,
  });

  final PlayerState player;
  final double width;
  final bool isMe, isActive, isHost, isTeammate, isLinked, pendingElimination;
  final int voteCount;
  final String? knownRole;
  final bool knownRolePrivate, targetable, selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = player;
    final borderColor = selected
        ? Colors.amber
        : targetable
            ? Colors.lightBlueAccent
            : isActive
                ? Colors.greenAccent
                : Colors.white24;
    final thick = selected || targetable || isActive;
    final status = p.eliminated
        ? Colors.grey
        : (p.connected ? Colors.greenAccent : Colors.redAccent);

    return SizedBox(
      width: width,
      child: Opacity(
        opacity: p.eliminated ? 0.5 : 1,
        child: Card(
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: borderColor, width: thick ? 2.5 : 1),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Stack(clipBehavior: Clip.none, children: [
                    AvatarView(p.avatarId, size: 40),
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Icon(Icons.circle, size: 12, color: status),
                    ),
                  ]),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                        '${p.username}${isMe ? ' (tú)' : ''}',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          decoration: p.eliminated ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      if (p.eliminated)
                        Text(p.revealedRole ?? 'eliminado',
                            style: Theme.of(context).textTheme.bodySmall)
                      else
                        Row(children: [
                          GoldChip(p.gold, size: 15),
                          const SizedBox(width: 10),
                          const Icon(Icons.style, size: 14),
                          Text(' ${p.handCount}'),
                        ]),
                    ]),
                  ),
                  if (voteCount > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.amber,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text('x$voteCount',
                          style: const TextStyle(
                              color: Colors.black, fontWeight: FontWeight.w800, fontSize: 14)),
                    ),
                ]),
                if (!p.eliminated) ...[
                  const SizedBox(height: 6),
                  Row(children: [
                    for (var i = 0; i < p.eliminationThreshold; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: 3),
                        child: Icon(
                          i < p.accusations ? Icons.circle : Icons.circle_outlined,
                          size: 13,
                          color: i < p.accusations ? Colors.redAccent : Colors.white38,
                        ),
                      ),
                    const SizedBox(width: 4),
                    Text('acusaciones',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 10)),
                  ]),
                ],
                const SizedBox(height: 4),
                Wrap(spacing: 4, runSpacing: 2, children: [
                  if (isHost) const _Tag(Icons.star, Colors.amber, 'Anfitrión'),
                  if (knownRole != null)
                    Tooltip(
                      message: knownRolePrivate
                          ? 'Rol visto por ti con Revelar (solo tú lo sabes)'
                          : 'Rol revelado públicamente',
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        RoleBadge(knownRole, size: 18),
                        if (knownRolePrivate) const Icon(Icons.visibility, size: 12),
                      ]),
                    ),
                  if (isTeammate) const _Tag(Icons.group, Color(0xFF7CB342), 'Compañero goblin'),
                  if (isLinked) const _Tag(Icons.link, Color(0xFF26A69A), 'Enlazado'),
                  if (p.cloaked) const _Tag(Icons.visibility_off, Color(0xFF7E57C2), 'Capa'),
                  if (p.shields > 0) _Tag(Icons.shield, const Color(0xFF42A5F5), 'Escudo ×${p.shields}'),
                  if (!p.connected && !p.eliminated)
                    const _Tag(Icons.wifi_off, Colors.redAccent, 'Desconectado'),
                  if (p.botControlled) const _Tag(Icons.smart_toy, Colors.white70, 'Bot'),
                  if (pendingElimination)
                    const _Tag(Icons.warning_amber, Colors.redAccent, 'Eliminación pendiente'),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.icon, this.color, this.tooltip);
  final IconData icon;
  final Color color;
  final String tooltip;

  @override
  Widget build(BuildContext context) =>
      Tooltip(message: tooltip, child: Icon(icon, size: 17, color: color));
}
