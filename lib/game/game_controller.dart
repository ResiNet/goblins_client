import 'dart:async';

import 'package:flutter/foundation.dart';

import '../protocol/events.dart';
import '../protocol/models.dart';
import '../session/session_store.dart';
import '../transport/game_transport.dart';
import 'trivia_bank.dart';

/// Cerebro del cliente: mantiene el estado y garantiza la reconexión.
///
/// Regla de oro: CADA vez que el enlace pasa a "connected" y hay sesión
/// guardada, se envía room:rejoin {code, playerId}. El servidor responde con
/// el estado completo (room:update + game:you + chat:history), así que no hay
/// que reconstruir nada a mano. Toda la UI se pinta solo desde este estado.
class GameController extends ChangeNotifier {
  GameController({
    required this.transport,
    required this.store,
    this.activityInterval = const Duration(seconds: 3),
    TriviaBank? trivia,
  }) : trivia = trivia ?? TriviaBank(const []);

  final GameTransport transport;
  final SessionStore store;
  final Duration activityInterval;
  TriviaBank trivia;

  LinkStatus link = LinkStatus.disconnected;
  SavedSession? session;
  RoomState? room;
  MyPrivate? me;
  NightGoblinState? nightState;
  List<ChatMessage> chat = [];
  List<String> gameLog = [];
  final List<CardPlayedEvent> feed = []; // cartas jugadas (sin duplicados por id)
  final List<String> recentEvents = [];
  final List<String> privateNotes = []; // lo que has visto en secreto (p. ej. Revelar)

  /// Roles que TÚ has visto con Revelar, por nombre de usuario ('goblin' | 'hero').
  /// El servidor solo se lo envía a quien juega la carta; los demás no lo reciben.
  final Map<String, String> seenRoles = {};
  String? lastUsername; // último nombre usado (para rellenarlo en la pantalla de inicio)
  String? notice; // mensaje persistente (p. ej. "la partida ya no existe")

  final _notices = StreamController<String>.broadcast();

  /// Avisos efímeros para mostrar como SnackBar (cartas jugadas, votos...).
  Stream<String> get notices => _notices.stream;

  StreamSubscription<LinkStatus>? _statusSub;
  StreamSubscription<ServerMessage>? _msgSub;
  Timer? _activityTimer;
  bool _foreground = true;
  bool _rejoinInFlight = false;
  bool _resynced = false;
  final Set<String> _seenCardEvents = {};

  String? get myId => session?.playerId;
  PlayerState? get meInRoom => room?.player(myId);
  bool get isMyTurn => room?.game?.activePlayerId == myId;

  // ------------------------------------------------------------- ciclo de vida
  Future<void> init() async {
    session = await store.load();
    lastUsername = await store.loadLastUsername();
    trivia = await TriviaBank.load();
    _statusSub = transport.status.listen(_onStatus);
    _msgSub = transport.messages.listen(_onMessage);
    await transport.connect();
    notifyListeners();
  }

  void setForeground(bool fg) {
    _foreground = fg;
    if (fg && !transport.isConnected) transport.forceReconnect();
  }

  void onNetworkChanged(bool online) {
    if (online && !transport.isConnected) transport.forceReconnect();
  }

  @override
  void dispose() {
    _activityTimer?.cancel();
    _statusSub?.cancel();
    _msgSub?.cancel();
    _notices.close();
    transport.close();
    super.dispose();
  }

  // --------------------------------------------------------------- conexión
  void _onStatus(LinkStatus s) {
    link = s;
    if (s == LinkStatus.connected) {
      _resynced = false;
      _startActivity();
      _rejoin();
    } else {
      _activityTimer?.cancel();
    }
    notifyListeners();
  }

  Future<void> _rejoin() async {
    final s = session;
    if (s == null || _rejoinInFlight) return;
    _rejoinInFlight = true;
    try {
      for (var attempt = 0; attempt < 4 && link == LinkStatus.connected; attempt++) {
        final ack = await transport
            .emit(Events.roomRejoin, {'code': s.code, 'playerId': s.playerId});
        if (ack.ok) return; // room:update y game:you llegan solos
        if (ack.errorCode == ErrorCodes.roomNotFound) {
          await forgetSession();
          notice = 'La partida ya no existe.';
          notifyListeners();
          return;
        }
        // Otros errores: no sabemos aún sus códigos; reintenta con espera.
        await Future<void>.delayed(Duration(milliseconds: 400 * (attempt + 1)));
      }
    } finally {
      _rejoinInFlight = false;
    }
  }

  void _startActivity() {
    _activityTimer?.cancel();
    _activityTimer = Timer.periodic(activityInterval, (_) {
      final code = session?.code;
      if (code != null && _foreground && link == LinkStatus.connected) {
        transport.fire(Events.gameActivity, {'code': code});
      }
    });
  }

  /// Tras reentrar en una partida en curso, la web pide el log y reanuda el timer.
  void _resync() {
    if (_resynced) return;
    _resynced = true;
    final code = session?.code;
    if (code == null) return;
    transport.fire(Events.gameTurnTimerResume, {'code': code});
    transport.emit(Events.gameGetLog, {'code': code, 'since': 0}).then((ack) {
      if (!ack.ok) return;
      final entries = ack.data['entries'];
      if (entries is List) {
        gameLog = [for (final e in entries) asMap(e)['text']?.toString() ?? ''];
        notifyListeners();
      }
    });
  }

  // ---------------------------------------------------------------- mensajes
  void _onMessage(ServerMessage m) {
    switch (m.event) {
      case Events.roomUpdate:
        final prevLog = room?.game?.raw['logCount'];
        room = RoomState.fromJson(asMap(m.data));
        final g = room?.game;
        if (g != null && g.raw['logCount'] != prevLog) _refreshLog();
        if (g == null || !g.isNight) nightState = null;
        if (room?.state == 'lobby') {
          privateNotes.clear();
          seenRoles.clear();
        }
      case Events.gameYou:
        me = MyPrivate.fromJson(asMap(m.data));
        _resync();
      case Events.gameNightGoblinState:
        nightState = NightGoblinState.fromJson(asMap(m.data));
      case Events.gameCardPlayed:
        final ev = CardPlayedEvent.fromJson(asMap(m.data));
        if (_seenCardEvents.add(ev.id)) {
          feed.insert(0, ev);
          if (feed.length > 30) feed.removeLast();
          _notices.add(ev.text);
        }
      case Events.gameCardResult:
        final res = asMap(m.data);
        if (res['kind'] == 'revealed-role') {
          final msg = 'Viste el rol de ${res['targetUsername']}: ${_roleEs(res['role'])}';
          privateNotes.add(msg);
          final seenUser = res['targetUsername']?.toString();
          final seenRole = res['role']?.toString();
          if (seenUser != null && seenRole != null) seenRoles[seenUser] = seenRole;
          _notices.add(msg);
        }
      case Events.gameTestifyReveal:
        final testify = asMap(m.data);
        _notices.add('${testify['username']} revela su rol: ${_roleEs(testify['role'])}');
      case Events.gameVoteResult:
        final r = VoteResult.fromJson(asMap(m.data));
        _notices.add('Votación: ${r.winnerUsernames.join(', ')} '
            'recibe${r.winnerUsernames.length > 1 ? 'n' : ''} ${r.accusationsEach} acusación(es)');
      case Events.chatHistory:
        chat = [
          for (final c in (m.data is List ? m.data as List : const [])) ChatMessage.fromJson(asMap(c))
        ];
      case Events.chatMessage:
        chat = [...chat, ChatMessage.fromJson(asMap(m.data))];
      default:
        recentEvents.add(m.event);
        if (recentEvents.length > 50) recentEvents.removeAt(0);
    }
    notifyListeners();
  }

  void _refreshLog() {
    final code = session?.code;
    if (code == null || !transport.isConnected) return;
    transport.emit(Events.gameGetLog, {'code': code, 'since': 0}).then((ack) {
      final entries = ack.data['entries'];
      if (ack.ok && entries is List) {
        gameLog = [for (final e in entries) asMap(e)['text']?.toString() ?? ''];
        notifyListeners();
      }
    });
  }

  // ----------------------------------------------------------- entrar / salir
  Future<String?> createRoom(String username) =>
      _enter(Events.roomCreate, {'username': username}, username);

  Future<String?> joinRoom(String username, String code) => _enter(
      Events.roomJoin, {'username': username, 'code': code.trim().toUpperCase()}, username);

  /// Devuelve un mensaje de error, o null si todo fue bien.
  Future<String?> _enter(String event, Map<String, dynamic> data, String username) async {
    final ack = await transport.emit(event, data);
    if (!ack.ok) return ack.errorMessage ?? ack.errorCode ?? 'Error desconocido';
    final code = ack.data['code']?.toString();
    final id = ack.data['playerId']?.toString();
    if (code == null || id == null) return 'Respuesta inesperada del servidor';
    session = SavedSession(code: code, playerId: id, username: username);
    await store.save(session!);
    lastUsername = username;
    await store.saveLastUsername(username);
    notifyListeners();
    await _rejoin(); // el cliente web hace rejoin justo después de crear/unirse
    return null;
  }

  /// Sale de la sala (room:leave) y olvida la partida. Si estás en plena partida,
  /// para los demás pasas a "desconectado" (podrán votar tu expulsión).
  Future<void> leaveRoom() async {
    final code = session?.code;
    if (code != null && transport.isConnected) {
      await transport.emit(Events.roomLeave, {'code': code});
    }
    await forgetSession();
  }

  /// Revancha: vuelve la sala al lobby (lo envió el anfitrión tras el final).
  Future<Ack> backToLobby() => _send(Events.roomBackToLobby);

  /// Olvida la partida en este dispositivo.
  /// (No se observó un evento de "salir"; si existe, hay que capturarlo.)
  Future<void> forgetSession() async {
    await store.clear();
    session = null;
    room = null;
    me = null;
    nightState = null;
    chat = [];
    gameLog = [];
    feed.clear();
    privateNotes.clear();
    seenRoles.clear();
    _seenCardEvents.clear();
    notifyListeners();
  }

  // ----------------------------------------------------------------- acciones
  Future<Ack> _send(String event, [Map<String, dynamic> extra = const {}]) {
    final code = session?.code;
    if (code == null) return Future.value(Ack.failure('NO_SESSION', 'No hay partida'));
    return transport.emit(event, {'code': code, ...extra});
  }

  // lobby
  Future<Ack> startCountdown() => _send(Events.roomStartCountdown);
  Future<Ack> skipTutorial() => _send(Events.roomSkipTutorial);
  Future<Ack> selectAvatar(int avatarId) =>
      _send(Events.playerSelectAvatar, {'avatarId': avatarId});

  // día
  Future<Ack> acknowledgeRole() => _send(Events.gameAcknowledgeRole);
  Future<Ack> commonwealthAction(int amount) =>
      _send(Events.gameCommonwealthAction, {'amount': amount});
  Future<Ack> playCard(int index, String? targetId, {String? secondTargetId}) =>
      _send(Events.gamePlayCard, {
        'cardIndex': index,
        if (targetId != null) 'targetPlayerId': targetId,
        if (secondTargetId != null) 'secondTargetPlayerId': secondTargetId, // Enlazados
      });
  Future<Ack> endTurn() => _send(Events.gameEndTurn);

  // robo de cartas (carta "draw"): se queda la carta keepIndex y la otra va a recipientId
  Future<Ack> resolveDraw(int keepIndex, String recipientId) {
    final id = me?.pendingDrawId;
    if (id == null) return Future.value(Ack.failure('NO_DRAW', 'No hay robo pendiente'));
    return _send(Events.gameResolveDraw,
        {'keepIndex': keepIndex, 'recipientPlayerId': recipientId, 'actionId': id});
  }

  // Robin Hood: primero robar (hasta maxSteal) y luego repartir (giveAway). allocations = {idJugador: oro}
  Future<Ack> resolveRobinHoodSteal(Map<String, int> allocations) =>
      _send(Events.gameResolveRobinHoodSteal, {'allocations': allocations});
  Future<Ack> resolveRobinHood(Map<String, int> allocations) =>
      _send(Events.gameResolveRobinHood, {'allocations': allocations});

  // Mago: copia una carta ya jugada. targetId solo para cartas con objetivo (sin verificar).
  Future<Ack> wizardReplay(int cardIndex, String copiedCardId, {String? targetId}) =>
      _send(Events.gameWizardReplay, {
        'cardIndex': cardIndex,
        'copiedCardId': copiedCardId,
        if (targetId != null) 'targetPlayerId': targetId,
      });

  // Vida extra: durante una eliminación pendiente, sube el límite del objetivo a 4 (cuesta 5 de oro)
  Future<Ack> saveCard(int cardIndex, String targetId) =>
      _send(Events.gameSaveCard, {'cardIndex': cardIndex, 'targetPlayerId': targetId});

  // consejo / votación
  Future<Ack> startVote() => _send(Events.gameStartVote);
  Future<Ack> castVote(String targetId) =>
      _send(Events.gameCastVote, {'targetPlayerId': targetId});

  // noche
  Future<Ack> updateNightSelection(Map<String, int> selections) =>
      _send(Events.gameUpdateNightSelection, {'selections': selections});
  Future<Ack> submitNight({bool overrideAfk = false}) =>
      _send(Events.gameSubmitNight, {'overrideAfk': overrideAfk});
  Future<Ack> answerTrivia(bool correct) =>
      _send(Events.gameTriviaAnswer, {'correct': correct});

  // chat (solo se observó el canal 'goblin')
  Future<Ack> sendChat(String text, {required String channel}) =>
      _send(Events.chatSend, {'channel': channel, 'text': text});

  Future<Ack> voteKickDisconnected() => _send(Events.gameVoteKickDisconnected);
}

String _roleEs(dynamic role) => switch (role?.toString()) {
      'goblin' => 'GOBLIN',
      'hero' => 'HÉROE',
      final other => other ?? '?',
    };
