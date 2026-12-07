# Protocolo de Goblin's Gambit (borrador deducido de capturas propias)

Fuente: 2 capturas con `gg_capture.py` (4 y 5 jugadores, partidas completas).
Estado: **sin verificar con una caída de red real** (ver "Pendiente").

## Transporte
- Socket.IO v4 (`EIO=4`) sobre `https://goblinsgambit.io/socket.io/`.
- La web empieza con polling y sube a WebSocket (`2probe`/`3probe`/`5`). El cliente móvil
  conecta directo por WebSocket.
- Ping de Engine.IO cada ~25 s (el cliente responde pong; la librería lo hace sola).
- Todos los eventos del cliente llevan un único objeto como argumento y casi todos
  piden **ack**. Ack correcto: `{"ok": true, ...}`. Ack con error:
  `{"ok": false, "error": {"code": "...", "message": "..."}}`.
- Códigos de error vistos: `ROOM_NOT_FOUND`, `USERNAME_TAKEN`.

## Identidad y sesión
- `room:create {username}` y `room:join {username, code}` devuelven en el ack
  `{ok, code, playerId}`. `playerId` es un UUID estable: **es la credencial para volver**.
- La web lo guarda en `sessionStorage["gg:session:<CODE>"]` (por pestaña; por eso una
  pestaña nueva intenta `room:join` y recibe `USERNAME_TAKEN`). La app móvil lo guarda
  de forma persistente.
- Justo después de crear/unirse, la web envía `room:rejoin` para asociar el socket a la sala.

## Salir y revancha
- `room:leave {code}` → ack `{ok:true}`. En partida, el jugador queda `connected:false` para los demás
  (sigue en la lista); en el lobby desaparece. Si el anfitrión sale, el cargo pasa a otro jugador.
- Tras `winner`, el anfitrión envía `room:backToLobby {code}` → `state:"lobby"`, `game` vacío,
  oro/cartas reiniciados y chat vacío; los jugadores que se habían ido siguen como desconectados.

## Reconexión
1. Conectar el socket.
2. Enviar `room:rejoin {code, playerId}` → ack `{ok: true}` (idempotente: se pueden
   enviar varios seguidos).
3. El servidor responde en ~150 ms con: `room:update` (estado público completo),
   `game:you` (tu rol y mano, solo si la partida ha empezado) y `chat:history`.
4. La web además envía `game:turnTimerResume {code}` y `game:getLog {code, since: 0}`
   (ack `{ok, entries:[{id,text,ts}]}`).

## Presencia y desconexiones
- El cliente envía `game:activity {code}` (sin ack) cada ~2–3 s mientras la pestaña está activa.
- Un jugador sin conexión aparece en `room:update` con `players[].connected = false`
  (observado ~10 s después de dejar de comunicarse). La partida continúa y conserva su sitio.
- Medido: ~14 s entre el último mensaje del jugador y `connected=false`.
- Si le toca el turno, la partida se bloquea hasta votar:
  `game:voteKickDisconnectedPlayer {code}` (sin objetivo). Con todos los demás
  jugadores conectados votando (5/5 en una sala de 6), el jugador queda eliminado ("disconnected and removed by the
  group") y se revela su rol. Existe `disconnectSkipVoterIds` (saltar turno), no probado.
- `botControlled` siempre fue `false` en estas pruebas.

## Cliente → servidor
| Evento | Datos (además de `code`) |
|---|---|
| `room:create` | `username` |
| `room:join` | `username`, `code` |
| `room:joinSpectator` | `code` (→ `ROOM_NOT_FOUND` si no existe) |
| `room:rejoin` | `code`, `playerId` |
| `room:startCountdown`, `room:skipTutorial` | — |
| `player:selectAvatar` | `avatarId` |
| `game:acknowledgeRole`, `game:endTurn`, `game:startVote` | — |
| `game:turnTimerPause` / `game:turnTimerResume` | — |
| `game:commonwealthAction` | `amount` |
| `game:playCard` | `cardIndex`, `targetPlayerId` |
| `game:resolveDraw` | `keepIndex`, `recipientPlayerId`, `actionId` |
| `game:castVote` | `targetPlayerId` |
| `game:updateNightSelection` | `selections` ({playerId: n}) |
| `game:submitNight` | `overrideAfk` |
| `game:triviaAnswer` | `correct` |
| `game:getLog` | `since` |
| `game:voteKickDisconnectedPlayer` | — |
| `game:activity` | — (sin ack) |
| `chat:send` | `channel` (visto: `goblin`), `text` |

## Servidor → cliente
| Evento | Contenido |
|---|---|
| `room:update` | `code, state (lobby/countdown/tutorial/started), hostId, players[], countdownEndsAt, minPlayers, maxPlayers, isPublic, game{day, phase, activePlayerId, turnStep, turnDeadline, commonwealth, pendingVote, pendingCouncil, night, disconnectSkipVoterIds, disconnectKickVoterIds, winner, ...}, spectatorCount, watchers` |
| `players[]` | `id, username, avatarId, connected, botControlled, gold, handCount, accusations, revealedRole, eliminated, shields, eliminationThreshold, cloaked, hasTakenTurnToday, triviaCorrect` |
| `game:you` | `role`, `hand[]`, `pendingCardResult` (**solo tu información privada**) |
| `game:nightGoblinState` | estado de la fase de noche para goblins |
| `game:cardPlayed`, `game:cardResult`, `game:voteResult` | resultados de acciones |
| `chat:history` (lista), `chat:message` | chat |


## Flujo de partida (confirmado en capturas)
1. `lobby` → `countdown` → `tutorial` → `started`. Al empezar, cada jugador recibe `game:you`
   y envía `game:acknowledgeRole`.
2. **Día**, por turnos (`game.activePlayerId`):
   - paso `commonwealth`: `game:commonwealthAction {amount}` (>0 toma del bote, 0 nada,
     <0 aporta; se vieron 1–4 y −2).
   - paso `gambit`: `game:playCard` (0..n cartas) y `game:endTurn`.
3. **Noche** (`game.phase = "night"`, `game.night = {number, allowance, readyCount, totalCount,
   goblinsSubmitted}`): los goblins reparten hasta `allowance` acusaciones con
   `game:updateNightSelection {selections:{playerId:n}}` y confirman con
   `game:submitNight {overrideAfk}`. El servidor les envía `game:nightGoblinState`
   (`mySelection`, `allSelections`, `unanimous`, `submitted`, `canOverrideAfk`...).
   Los demás responden trivia: `game:triviaAnswer {correct}` (las preguntas viven en el
   cliente web; no pasan por la red).
4. Fin: `game.winner = {winner: "goblin"|"hero", reason}` (visto: "The Goblins collectively hold enough gold to win."). La sala sigue en `state:"started"`.

## Cartas (confirmadas en capturas)
`game:playCard` = `{code, cardIndex}` o `{code, cardIndex, targetPlayerId}`; el ack es `{ok:true}`.
Resultado público: `game:cardPlayed {id, cardId, cardName, cardDescription, username,
targetUsername, ts}` (puede llegar repetido: deduplicar por `id`).

| Carta | Cómo se juega |
|---|---|
| `accuse` | objetivo jugador o `"__dragon__"` |
| `remove`, `cloak`, `shield`, `dagger`, `dragon`, `alchemist` | objetivo jugador |
| `reveal` | objetivo jugador → solo a ti: `game:cardResult {kind:"revealed-role", role, targetUsername}` (efímero: no queda en `game:you`) |
| `testify` | sin objetivo → a todos: `game:testifyReveal {playerId, username, role}` (y `players[].revealedRole`) |
| `gold-coins`, `gold-chest`, `council`, `draw`, `robin-hood` | sin objetivo |
| `wizard` | **no** usa playCard: `game:wizardReplay {cardIndex, copiedCardId}` con un id de `game.playedCardIds`; el servidor emite `cardPlayed` de la carta copiada. Copiar cartas con objetivo: sin verificar |
| `extra-life` | reactiva: durante `pendingEliminations`, `game:saveCard {cardIndex, targetPlayerId}` (5 de oro; el límite del objetivo pasa a 4) |
| `linked` | **dos objetivos**: `{cardIndex, targetPlayerId, secondTargetPlayerId}`; `game.linkedPair=[idA,idB]`; `cardPlayed` incluye `secondTargetUsername`. Si uno es eliminado, el otro también; la Capa protege a su portador; jugarla de nuevo sustituye el par; Vida extra/Rey sobre uno sube el límite de ambos a 4 |
| `king` | reactiva como `extra-life` (7 de oro; sube el límite a 4 y borra las acusaciones). **No se ha visto usar**: se asume `game:saveCard` con el índice del Rey |

### Robin Hood (2 pasos, guiados por `game:you.pendingCardResult`)
1. `{kind:"robin-hood-steal", maxSteal:3}` → `game:resolveRobinHoodSteal {allocations:{playerId:n}}` (total ≤ maxSteal).
2. `{kind:"robin-hood-distribute", giveAway:2, stolenFromUsernames[]}` →
   `game:resolveRobinHood {allocations:{playerId:n}}` (total = giveAway: 2 a uno, o 1+1 a dos).

### Costes (de las cartas físicas)
accuse 0 (2ª al mismo jugador en un turno: 3; 3ª: 5) · remove 2 · alchemist 3 · cloak 3 · shield 3 ·
linked 3 · dragon 2 · dagger 8 · reveal 7 · council 4 · draw 1 · gold-chest 0 · gold-coins 0 ·
robin-hood 0 · extra-life 5 · king 7 · wizard variable (coste de la copiada −1, mín. 0; Cofre y
Monedas copiados añaden +1). `draw`: la carta sobrante va a un jugador con ≤3 cartas.

### Vida extra
`pendingEliminations = [{targetId, deadline}]` (~30 s). Tras `game:saveCard` desaparece la
eliminación y `players[].eliminationThreshold` del objetivo pasa de 3 a 4.

## Robo (`draw`)
Tras jugarla llega `game:you` con `pendingCardResult {kind:"drawn-cards", cards:[a,b]}` y
`pendingDrawId`. Se resuelve con
`game:resolveDraw {keepIndex, recipientPlayerId, actionId: pendingDrawId}`.

## Consejo y votación (`council`)
`game.pendingCouncil = {starterId}` → quien la jugó envía `game:startVote` →
`game.pendingVote = {starterId, order[], votes{}, deadline}`; cada jugador, por turno,
`game:castVote {targetPlayerId}` → `game:voteResult {winnerIds, winnerUsernames, accusationsEach}`.
`pendingVote.votes` es `{votanteId: objetivoId}` (confirmado); el iniciador vota el último.

## Eliminaciones y Dragón
`game.pendingEliminations = [{targetId, deadline}]` (ventana antes de eliminar).
`game.dragon = {gold, accusations, eliminationThreshold, cloaked, shields}`;
`game.turnAccusations` usa la clave `"__dragon__"` para el Dragón.

## Chat
`chat:send {channel:"goblin", text}` → `chat:message {id, channel, fromId, fromUsername, text,
sentAt}`; `chat:history` trae la lista. Solo se observó el canal `goblin`.

## Pendiente de capturar
1. **Caída de red real** (`offline 5/15/30/60` del script): ¿socket nuevo con otro `sid`? ¿`room:rejoin`
   funciona tras la caída? ¿expulsión automática? (Solo se midió el cierre de un cliente: ~14 s.)
2. Carta `king`; `pendingForcedDiscards`; Mago copiando una carta con objetivo.
3. Qué da la trivia; canal de chat público; códigos de error (sala llena, inexistente...).

## Aviso
Este cliente es no oficial. Úsalo con tu cuenta y con prudencia; antes de publicarlo en una
tienda conviene tener el permiso de los creadores.
