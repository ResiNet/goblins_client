import 'package:flutter_test/flutter_test.dart';
import 'package:goblins_client/data/card_catalog.dart';
import 'package:goblins_client/protocol/models.dart';

/// Formas tomadas de capturas reales (ids acortados).
void main() {
  test('RoomState de noche con votación, dragón y ganador', () {
    final room = RoomState.fromJson({
      'code': 'TURN-POET',
      'state': 'started',
      'hostId': 'h',
      'players': [
        {'id': 'a', 'username': 'ana', 'avatarId': 2, 'connected': true, 'gold': 3},
        {'id': 'b', 'username': 'bob', 'eliminated': true, 'revealedRole': 'goblin'},
      ],
      'game': {
        'day': 2,
        'phase': 'night',
        'activePlayerId': 'a',
        'commonwealth': 7,
        'turnStep': 'gambit',
        'turnAccusations': {'__dragon__': 1},
        'night': {'number': 1, 'allowance': 1, 'readyCount': 0, 'totalCount': 5, 'goblinsSubmitted': false},
        'pendingVote': {
          'starterId': 'c',
          'order': ['a', 'b', 'c'],
          'votes': {'a': 'b'},
          'deadline': 1795987106284,
        },
        'pendingCouncil': {'starterId': 'c'},
        'pendingEliminations': [
          {'targetId': 'b', 'deadline': 1}
        ],
        'dragon': {'gold': 2, 'accusations': 1, 'eliminationThreshold': 3, 'cloaked': false, 'shields': 0},
        'winner': {'winner': 'goblin', 'reason': 'Every Hero has been eliminated.'},
      },
    });
    final g = room.game!;
    expect(g.isNight, isTrue);
    expect(g.night!.number, 1);
    expect(g.pendingVote!.currentVoterId, 'b'); // 'a' ya votó
    expect(g.hasCouncilPending, isFalse); // ya hay votación en marcha
    expect(g.dragon!.gold, 2);
    expect(g.turnAccusations[dragonTargetId], 1);
    expect(g.pendingEliminations.single.targetId, 'b');
    expect(g.winner!.winner, 'goblin');
    expect(room.nameOf(dragonTargetId), 'Dragón');
    expect(room.living.map((p) => p.id), ['a']);
  });

  test('game:you con robo pendiente y game:nightGoblinState', () {
    final me = MyPrivate.fromJson({
      'role': 'goblin',
      'hand': ['cloak', 'remove'],
      'goblinTeammateIds': ['x'],
      'pendingCardResult': {'kind': 'drawn-cards', 'cards': ['accuse', 'accuse']},
      'pendingDrawId': 'd1',
    });
    expect(me.isGoblin, isTrue);
    expect(me.pendingCardResult!.cards.length, 2);
    expect(me.pendingDrawId, 'd1');

    final ns = NightGoblinState.fromJson({
      'allowance': 1,
      'mySelection': {'p': 1},
      'allSelections': {'g1': {}, 'g2': {'p': 1}},
      'unanimous': true,
      'submitted': false,
      'canOverrideAfk': false,
    });
    expect(ns.mySelectedTotal, 1);
    expect(ns.allSelections['g2']!['p'], 1);
  });

  test('Enlazados: linkedPair', () {
    final g = GameInfo.fromJson({
      'phase': 'day',
      'linkedPair': ['a', 'b'],
    });
    expect(g.linkedPair, ['a', 'b']);
    expect(GameInfo.fromJson({'phase': 'day'}).linkedPair, isEmpty);
  });

  test('Robin Hood: robar y repartir (pendingCardResult)', () {
    final steal = MyPrivate.fromJson({
      'role': 'hero',
      'hand': [],
      'pendingCardResult': {'kind': 'robin-hood-steal', 'maxSteal': 3},
    });
    expect(steal.pendingCardResult!.kind, 'robin-hood-steal');
    expect(steal.pendingCardResult!.maxSteal, 3);
    final give = MyPrivate.fromJson({
      'role': 'hero',
      'hand': [],
      'pendingCardResult': {
        'kind': 'robin-hood-distribute',
        'giveAway': 2,
        'stolenFromUsernames': ['1']
      },
    });
    expect(give.pendingCardResult!.giveAway, 2);
    expect(give.pendingCardResult!.stolenFromUsernames, ['1']);
  });

  test('catálogo: cartas conocidas y desconocidas', () {
    expect(CardCatalog.of('linked').target, CardTarget.twoPlayers);
    expect(CardCatalog.of('king').target, CardTarget.reactive);
    expect(CardCatalog.of('dagger').cost, 8);
    expect(CardCatalog.of('accuse').costLabel, 'Gratis');
    expect(CardCatalog.of('wizard').affordable(0), isTrue); // coste variable: se deja intentar
    expect(CardCatalog.of('dagger').affordable(7), isFalse);
    expect(CardCatalog.of('dagger').affordable(8), isTrue);
    expect(CardCatalog.of('wizard').target, CardTarget.wizard);
    expect(CardCatalog.of('extra-life').target, CardTarget.reactive);
    expect(CardCatalog.of('shield').target, CardTarget.player);
    expect(CardCatalog.of('alchemist').target, CardTarget.player);
    expect(CardCatalog.of('robin-hood').target, CardTarget.none);
    expect(CardCatalog.of('accuse').target, CardTarget.playerOrDragon);
    expect(CardCatalog.of('council').target, CardTarget.none);
    expect(CardCatalog.of('carta-nueva').name, 'carta-nueva'); // no revienta
  });
}
