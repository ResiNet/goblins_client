/// Modelos tolerantes: si el servidor añade campos, no se rompe nada.
/// Todos conservan el JSON original en [raw] por si hace falta algo más.
int? _i(dynamic v) => v is num ? v.toInt() : null;
List<String> _ls(dynamic v) => v is List ? [for (final e in v) e.toString()] : <String>[];

Map<String, dynamic> asMap(dynamic d) =>
    d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};

/// Id especial con el que el servidor identifica al Dragón (carta) como objetivo.
const dragonTargetId = '__dragon__';

class PlayerState {
  PlayerState.fromJson(Map<String, dynamic> j)
      : raw = j,
        id = (j['id'] ?? '').toString(),
        username = (j['username'] ?? '?').toString(),
        avatarId = _i(j['avatarId']) ?? 0,
        connected = j['connected'] != false,
        botControlled = j['botControlled'] == true,
        eliminated = j['eliminated'] == true,
        gold = _i(j['gold']) ?? 0,
        handCount = _i(j['handCount']) ?? 0,
        accusations = _i(j['accusations']) ?? 0,
        eliminationThreshold = _i(j['eliminationThreshold']) ?? 3,
        shields = _i(j['shields']) ?? 0,
        cloaked = j['cloaked'] == true,
        hasTakenTurnToday = j['hasTakenTurnToday'] == true,
        revealedRole = j['revealedRole']?.toString();

  final Map<String, dynamic> raw;
  final String id, username;
  final int avatarId, gold, handCount, accusations, eliminationThreshold, shields;
  final bool connected, botControlled, eliminated, cloaked, hasTakenTurnToday;
  final String? revealedRole;
}

class DragonState {
  DragonState.fromJson(Map<String, dynamic> j)
      : gold = _i(j['gold']) ?? 0,
        accusations = _i(j['accusations']) ?? 0,
        eliminationThreshold = _i(j['eliminationThreshold']) ?? 3,
        cloaked = j['cloaked'] == true,
        shields = _i(j['shields']) ?? 0;
  final int gold, accusations, eliminationThreshold, shields;
  final bool cloaked;
}

class NightInfo {
  NightInfo.fromJson(Map<String, dynamic> j)
      : number = _i(j['number']) ?? 0,
        allowance = _i(j['allowance']) ?? 0,
        readyCount = _i(j['readyCount']) ?? 0,
        totalCount = _i(j['totalCount']) ?? 0,
        goblinsSubmitted = j['goblinsSubmitted'] == true;
  final int number, allowance, readyCount, totalCount;
  final bool goblinsSubmitted;
}

/// Votación del Consejo. [votes] se asume {votanteId: objetivoId} (aún sin ver votos reales).
class PendingVote {
  PendingVote.fromJson(Map<String, dynamic> j)
      : starterId = j['starterId']?.toString(),
        order = _ls(j['order']),
        votes = {for (final e in asMap(j['votes']).entries) e.key: e.value.toString()},
        deadlineMs = _i(j['deadline']);
  final String? starterId;
  final List<String> order;
  final Map<String, String> votes;
  final int? deadlineMs;

  /// A quién le toca votar ahora (el primero del orden que aún no ha votado).
  String? get currentVoterId {
    for (final id in order) {
      if (!votes.containsKey(id)) return id;
    }
    return null;
  }
}

class PendingElimination {
  PendingElimination.fromJson(Map<String, dynamic> j)
      : targetId = (j['targetId'] ?? '').toString(),
        deadlineMs = _i(j['deadline']);
  final String targetId;
  final int? deadlineMs;
}

class WinnerInfo {
  WinnerInfo.fromJson(Map<String, dynamic> j)
      : winner = (j['winner'] ?? '').toString(), // 'goblin' | 'hero'
        reason = j['reason']?.toString();
  final String winner;
  final String? reason;
}

class GameInfo {
  GameInfo.fromJson(Map<String, dynamic> j)
      : raw = j,
        phase = j['phase']?.toString(), // 'day' | 'night'
        day = _i(j['day']),
        activePlayerId = j['activePlayerId']?.toString(),
        turnStep = j['turnStep']?.toString(), // 'commonwealth' | 'gambit'
        turnDeadlineMs = _i(j['turnDeadline']),
        commonwealth = _i(j['commonwealth']), // oro del bote común
        livingGoblins = _i(j['livingGoblins']) ?? 0,
        livingHeroes = _i(j['livingHeroes']) ?? 0,
        turnAccusations = {
          for (final e in asMap(j['turnAccusations']).entries) e.key: _i(e.value) ?? 0
        },
        playedCardIds = _ls(j['playedCardIds']),
        linkedPair = _ls(j['linkedPair']), // [idA, idB] o vacío
        dragon = j['dragon'] is Map ? DragonState.fromJson(asMap(j['dragon'])) : null,
        night = j['night'] is Map ? NightInfo.fromJson(asMap(j['night'])) : null,
        pendingVote =
            j['pendingVote'] is Map ? PendingVote.fromJson(asMap(j['pendingVote'])) : null,
        councilStarterId =
            j['pendingCouncil'] is Map ? asMap(j['pendingCouncil'])['starterId']?.toString() : null,
        pendingEliminations = [
          for (final e in (j['pendingEliminations'] as List? ?? const []))
            PendingElimination.fromJson(asMap(e))
        ],
        winner = j['winner'] is Map ? WinnerInfo.fromJson(asMap(j['winner'])) : null;

  final Map<String, dynamic> raw;
  final String? phase, activePlayerId, turnStep, councilStarterId;
  final int? day, turnDeadlineMs, commonwealth;
  final int livingGoblins, livingHeroes;
  final Map<String, int> turnAccusations;
  final List<String> playedCardIds, linkedPair;
  final DragonState? dragon;
  final NightInfo? night;
  final PendingVote? pendingVote;
  final List<PendingElimination> pendingEliminations;
  final WinnerInfo? winner;

  bool get isNight => phase == 'night';
  bool get hasCouncilPending => councilStarterId != null && pendingVote == null;

  DateTime? get turnDeadline => turnDeadlineMs == null
      ? null
      : DateTime.fromMillisecondsSinceEpoch(turnDeadlineMs!);
}

class RoomState {
  RoomState.fromJson(Map<String, dynamic> j)
      : raw = j,
        code = (j['code'] ?? '').toString(),
        state = (j['state'] ?? '').toString(), // lobby|countdown|tutorial|started
        hostId = j['hostId']?.toString(),
        minPlayers = _i(j['minPlayers']),
        maxPlayers = _i(j['maxPlayers']),
        spectatorCount = _i(j['spectatorCount']) ?? 0,
        players = [
          for (final p in (j['players'] as List? ?? const []))
            PlayerState.fromJson(asMap(p))
        ],
        game = j['game'] is Map ? GameInfo.fromJson(asMap(j['game'])) : null;

  final Map<String, dynamic> raw;
  final String code, state;
  final String? hostId;
  final int? minPlayers, maxPlayers;
  final int spectatorCount;
  final List<PlayerState> players;
  final GameInfo? game;

  PlayerState? player(String? id) {
    for (final p in players) {
      if (p.id == id) return p;
    }
    return null;
  }

  String nameOf(String? id) =>
      id == dragonTargetId ? 'Dragón' : (player(id)?.username ?? '?');

  List<PlayerState> get living => players.where((p) => !p.eliminated).toList();
  bool get anyDisconnected => players.any((p) => !p.connected && !p.eliminated);
}

class PendingCardResult {
  PendingCardResult.fromJson(Map<String, dynamic> j)
      : kind = (j['kind'] ?? '').toString(),
        cards = _ls(j['cards']),
        maxSteal = _i(j['maxSteal']),
        giveAway = _i(j['giveAway']),
        stolenFromUsernames = _ls(j['stolenFromUsernames']);

  /// 'drawn-cards' | 'robin-hood-steal' | 'robin-hood-distribute'
  final String kind;
  final List<String> cards; // drawn-cards
  final int? maxSteal; // robin-hood-steal
  final int? giveAway; // robin-hood-distribute
  final List<String> stolenFromUsernames;
}

/// Datos privados (evento game:you): solo lo que el servidor te envía a ti.
class MyPrivate {
  MyPrivate.fromJson(Map<String, dynamic> j)
      : role = j['role']?.toString(), // 'hero' | 'goblin'
        hand = _ls(j['hand']),
        goblinTeammateIds = _ls(j['goblinTeammateIds']),
        pendingDrawId = j['pendingDrawId']?.toString(),
        pendingCardResult = j['pendingCardResult'] is Map
            ? PendingCardResult.fromJson(asMap(j['pendingCardResult']))
            : null;

  final String? role;
  final List<String> hand, goblinTeammateIds;
  final String? pendingDrawId;
  final PendingCardResult? pendingCardResult;
  bool get isGoblin => role == 'goblin';
}

/// Estado nocturno de los goblins (evento game:nightGoblinState).
class NightGoblinState {
  NightGoblinState.fromJson(Map<String, dynamic> j)
      : allowance = _i(j['allowance']) ?? 0,
        mySelection = {
          for (final e in asMap(j['mySelection']).entries) e.key: _i(e.value) ?? 0
        },
        allSelections = {
          for (final e in asMap(j['allSelections']).entries)
            e.key: {for (final s in asMap(e.value).entries) s.key: _i(s.value) ?? 0}
        },
        unanimous = j['unanimous'] == true,
        submitted = j['submitted'] == true,
        canOverrideAfk = j['canOverrideAfk'] == true,
        allHeroesCloaked = j['allHeroesCloaked'] == true,
        afkGoblinIds = _ls(j['afkGoblinIds']),
        disconnectedGoblinIds = _ls(j['disconnectedGoblinIds']);

  final int allowance;
  final Map<String, int> mySelection;
  final Map<String, Map<String, int>> allSelections;
  final bool unanimous, submitted, canOverrideAfk, allHeroesCloaked;
  final List<String> afkGoblinIds, disconnectedGoblinIds;

  int get mySelectedTotal => mySelection.values.fold(0, (a, b) => a + b);
}

/// Evento game:cardPlayed (feed público de cartas jugadas).
class CardPlayedEvent {
  CardPlayedEvent.fromJson(Map<String, dynamic> j)
      : id = (j['id'] ?? '').toString(),
        cardId = (j['cardId'] ?? '').toString(),
        cardName = (j['cardName'] ?? '').toString(),
        username = (j['username'] ?? '?').toString(),
        targetUsername = j['targetUsername']?.toString();
  final String id, cardId, cardName, username;
  final String? targetUsername;

  String get text =>
      '$username jugó $cardName${targetUsername != null ? ' → $targetUsername' : ''}';
}

class VoteResult {
  VoteResult.fromJson(Map<String, dynamic> j)
      : winnerUsernames = _ls(j['winnerUsernames']),
        accusationsEach = _i(j['accusationsEach']) ?? 0;
  final List<String> winnerUsernames;
  final int accusationsEach;
}

class ChatMessage {
  ChatMessage.fromJson(Map<String, dynamic> j)
      : id = (j['id'] ?? '').toString(),
        channel = (j['channel'] ?? '').toString(),
        fromId = j['fromId']?.toString(),
        fromUsername = (j['fromUsername'] ?? '?').toString(),
        text = (j['text'] ?? '').toString(),
        sentAtMs = _i(j['sentAt']);
  final String id, channel, fromUsername, text;
  final String? fromId;
  final int? sentAtMs;
}
