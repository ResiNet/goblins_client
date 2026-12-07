import 'package:material_ui/material_ui.dart';

import '../assets/game_assets.dart';
import '../data/card_catalog.dart';
import '../game/game_controller.dart';
import '../protocol/models.dart';
import 'chat_panel.dart';
import 'day_panel.dart';
import 'night_panel.dart';
import 'pending_panels.dart';
import 'vote_panel.dart';
import 'widgets/card_sheets.dart';
import 'widgets/game_widgets.dart';
import 'widgets/hand_tray.dart';
import 'widgets/player_card.dart';

/// Partida en curso. Estructura:
///   · franja fija de estado (de quién es el turno y qué hacer; botón Terminar turno)
///   · pestañas Mesa / Registro / (Chat de goblins)
///   · mano siempre visible abajo
/// Jugar una carta: tócala → (si necesita objetivo) toca al jugador → confirma.
class GameView extends StatefulWidget {
  const GameView({super.key, required this.c, required this.room, required this.game});
  final GameController c;
  final RoomState room;
  final GameInfo game;

  @override
  State<GameView> createState() => _GameViewState();
}

class _GameViewState extends State<GameView> {
  int? _selIndex; // carta de la mano elegida, esperando objetivo
  String? _selId;
  String? _first; // Enlazados: primer jugador elegido

  GameController get c => widget.c;
  RoomState get room => widget.room;
  GameInfo get game => widget.game;

  bool get _blocked =>
      game.pendingVote != null || game.hasCouncilPending || c.me?.pendingCardResult != null;

  /// Motivo por el que una carta no se puede jugar ahora (null = se puede).
  String? _whyNot(CardDef def) {
    if (def.target == CardTarget.reactive) {
      return 'Es reactiva: se usa cuando alguien llega a 3 acusaciones.';
    }
    if (game.isNight) return 'De noche no se juegan cartas.';
    if (!c.isMyTurn) return 'No es tu turno.';
    if (game.turnStep == 'commonwealth') return 'Primero elige el oro de la mesa común.';
    if (_blocked) return 'Resuelve primero la acción pendiente.';
    final gold = c.meInRoom?.gold ?? 0;
    if (!def.affordable(gold)) return 'Te faltan ${def.cost! - gold} de oro.';
    return null;
  }

  bool _selValid(MyPrivate? me) {
    final i = _selIndex;
    final id = _selId;
    if (i == null || id == null || me == null) return false;
    if (i >= me.hand.length || me.hand[i] != id) return false;
    return _whyNot(CardCatalog.of(id)) == null;
  }

  void _clearSel() => setState(() {
        _selIndex = null;
        _selId = null;
        _first = null;
      });

  // ------------------------------------------------------------ jugar cartas
  Future<void> _onCardTap(int i) async {
    final me = c.me;
    if (me == null || i >= me.hand.length) return;
    final id = me.hand[i];
    final def = CardCatalog.of(id);
    final why = _whyNot(def);
    if (why != null) {
      await showCardInfo(context, id, note: why);
      return;
    }
    switch (def.target) {
      case CardTarget.none:
        await _confirmAndPlay(i);
      case CardTarget.wizard:
        await _playWizard(i);
      case CardTarget.reactive:
        break;
      case CardTarget.unknown:
        await _playUnknown(i);
      case CardTarget.player:
      case CardTarget.playerOrDragon:
      case CardTarget.twoPlayers:
        setState(() {
          if (_selIndex == i) {
            _selIndex = null;
            _selId = null;
          } else {
            _selIndex = i;
            _selId = id;
          }
          _first = null;
        });
    }
  }

  Future<void> _onTargetTap(String targetId) async {
    final idx = _selIndex;
    final id = _selId;
    if (idx == null || id == null) return;
    if (CardCatalog.of(id).target == CardTarget.twoPlayers) {
      if (_first == null) {
        setState(() => _first = targetId);
      } else if (_first == targetId) {
        setState(() => _first = null);
      } else {
        await _confirmAndPlay(idx, target: _first, second: targetId);
      }
      return;
    }
    await _confirmAndPlay(idx, target: targetId);
  }

  Future<void> _confirmAndPlay(int index, {String? target, String? second}) async {
    final me = c.me;
    if (me == null || index >= me.hand.length) return;
    final ok = await confirmPlay(
      context,
      cardId: me.hand[index],
      gold: c.meInRoom?.gold ?? 0,
      targetName: target == null ? null : room.nameOf(target),
      secondName: second == null ? null : room.nameOf(second),
    );
    if (!mounted || !ok) return;
    _clearSel();
    await runAction(context, () => c.playCard(index, target, secondTargetId: second));
  }

  /// Cartas de objetivo desconocido: diálogo clásico con "sin objetivo".
  Future<void> _playUnknown(int index) async {
    final def = CardCatalog.of(c.me!.hand[index]);
    final res = await pickPlayer(
      context,
      title: '${def.name}: elige objetivo',
      players: room.living,
      dragon: game.dragon,
      allowNone: true,
    );
    if (res == null || !mounted) return;
    await _confirmAndPlay(index, target: res.id);
  }

  /// Mago: copia el efecto de una carta ya jugada (game.playedCardIds).
  Future<void> _playWizard(int index) async {
    final options = game.playedCardIds.toSet().where((id) => id != 'wizard').toList();
    if (options.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Todavía no se ha jugado ninguna carta que copiar.')),
      );
      return;
    }
    final copied = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(title: const Text('Mago: ¿qué carta copias?'), children: [
        for (final id in options)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, id),
            child: Row(children: [
              Icon(CardCatalog.of(id).icon, color: CardCatalog.of(id).color),
              const SizedBox(width: 10),
              Text(CardCatalog.of(id).name),
            ]),
          ),
      ]),
    );
    if (copied == null || !mounted) return;
    final cdef = CardCatalog.of(copied);
    String? target;
    if (cdef.target == CardTarget.player ||
        cdef.target == CardTarget.playerOrDragon ||
        cdef.target == CardTarget.unknown) {
      final res = await pickPlayer(
        context,
        title: '${cdef.name}: elige objetivo',
        players: room.living,
        dragon: cdef.target == CardTarget.player ? null : game.dragon,
        allowNone: cdef.target == CardTarget.unknown,
      );
      if (res == null || !mounted) return;
      target = res.id;
    }
    if (!mounted) return;
    await runAction(context, () => c.wizardReplay(index, copied, targetId: target));
  }

  // ------------------------------------------------------------------ vista
  bool _targetable(PlayerState p, CardDef? sel) =>
      sel != null &&
      !p.eliminated &&
      (sel.target == CardTarget.player ||
          sel.target == CardTarget.playerOrDragon ||
          sel.target == CardTarget.twoPlayers);

  @override
  Widget build(BuildContext context) {
    final me = c.me;
    final myId = c.myId;
    final myGold = c.meInRoom?.gold ?? 0;
    final selValid = _selValid(me);
    final selDef = selValid ? CardCatalog.of(_selId!) : null;
    if (_selIndex != null && !selValid) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _selIndex != null && !_selValid(c.me)) _clearSel();
      });
    }

    final pendingTargets = {for (final e in game.pendingEliminations) e.targetId};
    final teammates = me?.goblinTeammateIds ?? const <String>[];
    final voteCounts = <String, int>{};
    for (final t in (game.pendingVote?.votes.values ?? const <String>[])) {
      voteCounts[t] = (voteCounts[t] ?? 0) + 1;
    }
    final reactive = <MapEntry<int, String>>[
      if (me != null)
        for (var i = 0; i < me.hand.length; i++)
          if (CardCatalog.of(me.hand[i]).target == CardTarget.reactive) MapEntry(i, me.hand[i]),
    ];
    final isGoblin = me?.isGoblin == true;
    final tabCount = isGoblin ? 3 : 2;

    return Container(
      decoration: _background(game.isNight),
      child: Column(children: [
        _banner(selDef),
        Expanded(
          child: DefaultTabController(
            key: ValueKey(tabCount),
            length: tabCount,
            child: Column(children: [
              TabBar(tabs: [
                const Tab(text: 'Mesa'),
                const Tab(text: 'Registro'),
                if (isGoblin) const Tab(text: 'Chat goblins'),
              ]),
              Expanded(
                child: TabBarView(children: [
                  _mesa(selDef, voteCounts, pendingTargets, teammates, reactive, myId),
                  _registro(),
                  if (isGoblin) ListView(
                    padding: const EdgeInsets.all(12),
                    children: [ChatPanel(c: c, channel: 'goblin', title: 'Chat de goblins')],
                  ),
                ]),
              ),
            ]),
          ),
        ),
        if (me != null)
          HandTray(
            hand: me.hand,
            gold: myGold,
            playable: [for (final id in me.hand) _whyNot(CardCatalog.of(id)) == null],
            selectedIndex: selValid ? _selIndex : null,
            onTap: _onCardTap,
            onLongPress: (i) => showCardInfo(context, me.hand[i], note: _whyNot(CardCatalog.of(me.hand[i]))),
          ),
      ]),
    );
  }

  Widget _banner(CardDef? selDef) {
    if (selDef != null) {
      final two = selDef.target == CardTarget.twoPlayers;
      return StatusBanner(
        color: Colors.amber.shade800,
        icon: Icons.touch_app,
        title: two
            ? (_first == null ? 'Enlazados: elige al primer jugador' : 'Ahora elige al segundo jugador')
            : '${selDef.name}: toca a un jugador',
        subtitle: two && _first != null ? 'Primero: ${room.nameOf(_first)}' : 'Se te pedirá confirmar antes de jugar',
        actions: [
          TextButton(
            onPressed: _clearSel,
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            child: const Text('Cancelar'),
          ),
        ],
      );
    }
    final me = c.me;
    if (game.isNight) {
      return StatusBanner(
        color: const Color(0xFF283593),
        icon: Icons.nightlight,
        title: 'Noche ${game.night?.number ?? ''}',
        subtitle: me?.isGoblin == true
            ? 'Elegid a quién acusar'
            : 'Los goblins están eligiendo · responde la trivia',
      );
    }
    final step = game.turnStep == 'commonwealth'
        ? 'Paso 1/2 · elige oro de la mesa común'
        : 'Paso 2/2 · juega cartas o termina el turno';
    if (c.isMyTurn) {
      return StatusBanner(
        color: const Color(0xFF2E7D32),
        icon: Icons.play_circle_fill,
        title: '¡Es tu turno!',
        subtitle: _blocked ? 'Resuelve primero la acción pendiente' : step,
        deadlineMs: game.turnDeadlineMs,
        actions: [
          if (game.turnStep == 'gambit')
            FilledButton(
              onPressed: _blocked ? null : () => runAction(context, c.endTurn),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Colors.black87,
              ),
              child: const Text('Terminar turno'),
            ),
        ],
      );
    }
    return StatusBanner(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      icon: Icons.hourglass_empty,
      title: 'Turno de ${room.nameOf(game.activePlayerId)}',
      subtitle: step,
      deadlineMs: game.turnDeadlineMs,
    );
  }

  Widget _mesa(
    CardDef? selDef,
    Map<String, int> voteCounts,
    Set<String> pendingTargets,
    List<String> teammates,
    List<MapEntry<int, String>> reactive,
    String? myId,
  ) {
    final me = c.me;
    return ListView(padding: const EdgeInsets.all(12), children: [
      _Header(c: c, room: room, game: game),
      if (game.pendingEliminations.isNotEmpty)
        Card(
          color: Colors.red.withValues(alpha: 0.15),
          child: ListTile(
            leading: const Icon(Icons.warning_amber, color: Colors.redAccent),
            title: const Text('Eliminación pendiente'),
            subtitle: Text(game.pendingEliminations.map((e) => room.nameOf(e.targetId)).join(', ')),
          ),
        ),
      if (me?.pendingCardResult != null)
        if (me!.pendingCardResult!.kind.startsWith('robin-hood'))
          RobinHoodPanel(c: c, room: room, pending: me.pendingCardResult!)
        else
          DrawPanel(c: c, room: room, pending: me.pendingCardResult!),
      if (game.pendingEliminations.isNotEmpty && reactive.isNotEmpty)
        SaveCardPanel(c: c, room: room, game: game, cards: reactive),
      if (game.linkedPair.length == 2)
        Card(
          child: ListTile(
            dense: true,
            leading: const Icon(Icons.link, color: Color(0xFF26A69A)),
            title: Text(
                'Enlazados: ${room.nameOf(game.linkedPair[0])} ↔ ${room.nameOf(game.linkedPair[1])}'),
            subtitle: const Text('Si uno es eliminado, el otro también.'),
          ),
        ),
      VotePanel(c: c, room: room, game: game),
      if (game.isNight)
        NightPanel(c: c, room: room, game: game)
      else
        DayPanel(c: c, room: room, game: game),
      if (c.privateNotes.isNotEmpty)
        Card(
          child: ExpansionTile(
            leading: const Icon(Icons.visibility),
            title: Text('Notas privadas (${c.privateNotes.length})'),
            children: [for (final n in c.privateNotes) ListTile(dense: true, title: Text(n))],
          ),
        ),
      const SizedBox(height: 8),
      Text('Mesa', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 6),
      LayoutBuilder(builder: (context, cons) {
        final cols = cons.maxWidth > 700 ? 3 : 2;
        final w = (cons.maxWidth - 8 * (cols - 1)) / cols;
        return Wrap(spacing: 8, runSpacing: 8, children: [
          for (final p in room.players)
            PlayerCard(
              player: p,
              width: w,
              isMe: p.id == myId,
              isHost: p.id == room.hostId,
              isActive: p.id == game.activePlayerId && !game.isNight,
              isTeammate: teammates.contains(p.id),
              isLinked: game.linkedPair.contains(p.id),
              pendingElimination: pendingTargets.contains(p.id),
              voteCount: voteCounts[p.id] ?? 0,
              knownRole: p.revealedRole ?? c.seenRoles[p.username],
              knownRolePrivate: p.revealedRole == null && c.seenRoles.containsKey(p.username),
              targetable: _targetable(p, selDef),
              selected: _first == p.id,
              onTap: _targetable(p, selDef) ? () => _onTargetTap(p.id) : null,
            ),
        ]);
      }),
      if (game.dragon != null)
        DragonTile(
          game.dragon!,
          selected: false,
          onTap: selDef != null && selDef.target == CardTarget.playerOrDragon
              ? () => _onTargetTap(dragonTargetId)
              : null,
        ),
      if (room.anyDisconnected)
        TextButton.icon(
          icon: const Icon(Icons.person_off),
          onPressed: () => runAction(context, c.voteKickDisconnected),
          label: const Text('Votar expulsión del jugador desconectado'),
        ),
      const SizedBox(height: 12),
    ]);
  }

  Widget _registro() {
    final empty = c.feed.isEmpty && c.gameLog.isEmpty;
    return ListView(padding: const EdgeInsets.all(12), children: [
      if (empty) const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('Todavía no hay actividad.'))),
      if (c.feed.isNotEmpty) ...[
        Text('Cartas jugadas', style: Theme.of(context).textTheme.titleSmall),
        for (final e in c.feed.take(15))
          ListTile(
            dense: true,
            leading: Icon(CardCatalog.of(e.cardId).icon, color: CardCatalog.of(e.cardId).color, size: 22),
            title: Text(e.text),
          ),
        const Divider(),
      ],
      if (c.gameLog.isNotEmpty) ...[
        Text('Registro de la partida', style: Theme.of(context).textTheme.titleSmall),
        for (final l in c.gameLog.reversed.take(60)) ListTile(dense: true, title: Text(l)),
      ],
    ]);
  }

  /// Fondo opcional assets/backgrounds/day|night.png; de noche, un tono más oscuro.
  BoxDecoration? _background(bool night) {
    final path = GameAssets.find(night ? GameAssets.bgNight : GameAssets.bgDay);
    if (path == null) return night ? const BoxDecoration(color: Color(0xFF0B1026)) : null;
    return BoxDecoration(
      image: DecorationImage(image: AssetImage(path), fit: BoxFit.cover, opacity: 0.25),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.c, required this.room, required this.game});
  final GameController c;
  final RoomState room;
  final GameInfo game;

  @override
  Widget build(BuildContext context) {
    final role = c.me?.role;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          Icon(game.isNight ? Icons.nightlight : Icons.wb_sunny,
              color: game.isNight ? Colors.indigoAccent : Colors.amber),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                game.isNight ? 'Noche ${game.night?.number ?? ''}' : 'Día ${game.day ?? '-'}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text('Goblins vivos ${game.livingGoblins} · Héroes vivos ${game.livingHeroes}',
                  style: Theme.of(context).textTheme.bodySmall),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(
                width: 22,
                height: 22,
                child: SafeAsset(
                  GameAssets.commonwealth,
                  fit: BoxFit.contain,
                  fallback: (_) => const Icon(Icons.savings, size: 20),
                ),
              ),
              const SizedBox(width: 4),
              GoldChip(game.commonwealth ?? 0),
            ]),
            if (role != null)
              Row(mainAxisSize: MainAxisSize.min, children: [
                RoleBadge(role, size: 20),
                const SizedBox(width: 4),
                Text(role == 'goblin' ? 'Goblin' : 'Héroe',
                    style: Theme.of(context).textTheme.bodySmall),
              ]),
          ]),
        ]),
      ),
    );
  }
}
