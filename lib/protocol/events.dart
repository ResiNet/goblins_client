/// Nombres de evento observados en tráfico real (Socket.IO v4).
/// Fuente: capturas propias; ver PROTOCOL.md.
abstract final class Events {
  // ---- cliente -> servidor (todos llevan {code} salvo create/join)
  static const roomCreate = 'room:create'; // {username} -> ack {ok, code, playerId}
  static const roomJoin = 'room:join'; // {username, code} -> ack {ok, code, playerId}
  static const roomJoinSpectator = 'room:joinSpectator'; // {code}
  static const roomRejoin = 'room:rejoin'; // {code, playerId} -> ack {ok}
  static const roomLeave = 'room:leave'; // {code} -> ack {ok}
  static const roomBackToLobby = 'room:backToLobby'; // {code} (revancha; lo envió el anfitrión)
  static const roomStartCountdown = 'room:startCountdown';
  static const roomSkipTutorial = 'room:skipTutorial';
  static const playerSelectAvatar = 'player:selectAvatar'; // {avatarId}
  static const gameActivity = 'game:activity'; // sin ack, cada ~2-3 s
  static const gameAcknowledgeRole = 'game:acknowledgeRole';
  static const gameTurnTimerResume = 'game:turnTimerResume';
  static const gameTurnTimerPause = 'game:turnTimerPause';
  static const gameGetLog = 'game:getLog'; // {since} -> ack {ok, entries:[{id,text,ts}]}
  static const gameCommonwealthAction = 'game:commonwealthAction'; // {amount}
  static const gameEndTurn = 'game:endTurn';
  static const gamePlayCard = 'game:playCard'; // {cardIndex, targetPlayerId}
  static const gameResolveDraw = 'game:resolveDraw'; // {keepIndex, recipientPlayerId, actionId}
  static const gameStartVote = 'game:startVote';
  static const gameCastVote = 'game:castVote'; // {targetPlayerId}
  static const gameUpdateNightSelection = 'game:updateNightSelection'; // {selections}
  static const gameSubmitNight = 'game:submitNight'; // {overrideAfk}
  static const gameTriviaAnswer = 'game:triviaAnswer'; // {correct}
  static const gameVoteKickDisconnected = 'game:voteKickDisconnectedPlayer';
  static const gameResolveRobinHoodSteal = 'game:resolveRobinHoodSteal'; // {allocations:{id:n}}
  static const gameResolveRobinHood = 'game:resolveRobinHood'; // {allocations:{id:n}}
  static const gameWizardReplay = 'game:wizardReplay'; // {cardIndex, copiedCardId}
  static const gameSaveCard = 'game:saveCard'; // {cardIndex, targetPlayerId} (Vida extra)
  static const chatSend = 'chat:send'; // {channel, text}

  // ---- servidor -> cliente
  static const roomUpdate = 'room:update'; // estado público completo
  static const gameYou = 'game:you'; // SOLO tu rol y tu mano
  static const gameNightGoblinState = 'game:nightGoblinState';
  static const gameCardPlayed = 'game:cardPlayed';
  static const gameCardResult = 'game:cardResult';
  static const gameVoteResult = 'game:voteResult';
  static const gameTestifyReveal = 'game:testifyReveal'; // {playerId, username, role}
  static const chatHistory = 'chat:history'; // lista
  static const chatMessage = 'chat:message';
}

/// Códigos de error vistos en acks {ok:false, error:{code,message}}.
abstract final class ErrorCodes {
  static const roomNotFound = 'ROOM_NOT_FOUND';
  static const usernameTaken = 'USERNAME_TAKEN';
}
