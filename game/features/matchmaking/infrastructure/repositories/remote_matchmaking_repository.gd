extends MatchmakingRepository
class_name RemoteMatchmakingRepository


const MATCHMAKING_EVENT := "MATCHMAKING_GAME"
const STATUS_FOUND := "FOUNDED"
const DEFAULT_GAME_MODE := "CATACLYSM"

# Handshake de preparação (contrato da API 2.4.0, confirmado por probe):
# - cliente envia {"type":"READY","gameId":...} (duplicado = no-op no servidor;
#   gameId errado = ERROR "the game was not found" só para o remetente);
# - quando os dois jogadores estão prontos, a API transmite
#   {"event":"START","gameId":...,"startAt":...} para ambos;
# - se o prazo expira, transmite PREPARATION_EXPIRED (gameId na raiz);
# - o FOUNDED traz preparationDeadline (ISO-8601) e turnEndsAt nulo.
const EVENT_READY := "READY"
const EVENT_START := "START"
const EVENT_PREPARATION_EXPIRED := "PREPARATION_EXPIRED"

var _websocket: WebSocketClient
var _current_user_provider: CurrentUserProvider

# Estado do handshake (fonte única, no repositório singleton).
var _pending_game_id: String = ""
var _ready_sent: bool = false
var _started_game_id: String = ""
var _preparation_deadline: String = ""


func _init(websocket: WebSocketClient, current_user_provider: CurrentUserProvider) -> void:
	_websocket = websocket
	_current_user_provider = current_user_provider

	_websocket.connected.connect(_on_connected)
	_websocket.connection_error.connect(_on_connection_error)
	_websocket.message_received.connect(_on_message_received)
	_websocket.disconnected.connect(_on_disconnected)



func start_search() -> void:
	if _websocket.is_socket_connected():
		return

	searching.emit()
	_websocket.connect_socket()


func cancel_search() -> void:
	_reset_handshake()
	_websocket.disconnect_socket()
	search_cancelled.emit()


func send_ready(game_id: String) -> void:
	if game_id.is_empty():
		return
	if game_id != _pending_game_id:
		AppLogger.debug("[HANDSHAKE] READY ignorado: gameId %s != preparação %s." % [game_id, _pending_game_id])
		return
	if _ready_sent:
		return
	if not _websocket.is_socket_connected():
		AppLogger.error("[HANDSHAKE] READY não enviado: websocket desconectado.")
		return

	_ready_sent = true
	_websocket.send({
		"type": EVENT_READY,
		"gameId": game_id
	})
	AppLogger.info("[HANDSHAKE] READY enviado para a partida %s. Aguardando START." % game_id)


func pending_game_id() -> String:
	return _pending_game_id


func is_match_started() -> bool:
	return not _started_game_id.is_empty()


func preparation_deadline() -> String:
	return _preparation_deadline




func _on_connected() -> void:
	AppLogger.info("Connected to matchmaking server.")
	_websocket.send({
		"type": MATCHMAKING_EVENT,
		"gameMode": DEFAULT_GAME_MODE
	})


func _on_disconnected() -> void:
	AppLogger.info("Disconnected from matchmaking server.")
	if not _pending_game_id.is_empty() and _started_game_id.is_empty():
		var failed_id := _pending_game_id
		_reset_handshake()
		preparation_failed.emit(failed_id, "connection_lost")


func _on_connection_error(message: String) -> void:
	AppLogger.error(message)
	error.emit(message)




func _on_message_received(message: WebSocketMessage) -> void:
	match message.event:
		MATCHMAKING_EVENT:
			_handle_matchmaking(message)
		EVENT_START:
			_handle_start(message)
		EVENT_READY:
			AppLogger.debug("[HANDSHAKE] READY ecoado pela API — ignorando.")
		EVENT_PREPARATION_EXPIRED:
			_handle_preparation_expired(message)
		"ERROR":
			_handle_error(message)
		"PARTICIPANT_DISCONNECTED", "PARTICIPANT_LEAVE":
			_handle_opponent_gone_during_preparation(message.event)
		"PARTICIPANT_RECONNECTED", "PLAYER_ACTION_RESULT", "TURN_EXPIRED", "GAME_OVER", "POWER_DISCARDED", "REMOVED_BECAUSE_INACTIVITY":
			AppLogger.debug("[MATCHMAKING] %s - ignorando (tratado pelo RemoteGameRepository)" % message.event)
			pass
		_:
			AppLogger.debug("Unhandled websocket event: %s" % message.event)


func _handle_start(message: WebSocketMessage) -> void:
	if _pending_game_id.is_empty():
		AppLogger.debug("[HANDSHAKE] START recebido sem preparação ativa — ignorando (atrasado?).")
		return

	var started_id := _message_game_id(message)

	if started_id.is_empty():
		# START sem gameId: aceita apenas se já enviamos READY desta preparação.
		if _ready_sent:
			_confirm_start(_pending_game_id)
		else:
			AppLogger.debug("[HANDSHAKE] START sem gameId antes do READY — ignorando.")
		return

	if started_id != _pending_game_id:
		AppLogger.debug("[HANDSHAKE] START da partida %s ignorado: preparação é %s." % [started_id, _pending_game_id])
		return

	if not _started_game_id.is_empty():
		AppLogger.debug("[HANDSHAKE] START duplicado para %s — ignorando." % started_id)
		return

	_confirm_start(started_id)


func _confirm_start(game_id: String) -> void:
	_started_game_id = game_id
	_pending_game_id = ""
	_ready_sent = false
	_preparation_deadline = ""
	match_started.emit(game_id)
	AppLogger.info("[HANDSHAKE] START confirmado para a partida %s." % game_id)


func _handle_preparation_expired(message: WebSocketMessage) -> void:
	# A API expirou a preparação (ex.: adversário não ficou pronto a tempo).
	# gameId vem na raiz; se não vier, tratamos como a nossa preparação.
	var expired_id := _message_game_id(message)
	if not _pending_game_id.is_empty() and not expired_id.is_empty() and expired_id != _pending_game_id:
		AppLogger.debug("[HANDSHAKE] PREPARATION_EXPIRED de outra partida (%s) — ignorando." % expired_id)
		return
	if _pending_game_id.is_empty() or not _started_game_id.is_empty():
		return
	var failed_id := _pending_game_id
	_reset_handshake()
	preparation_failed.emit(failed_id, "preparation_expired")
	AppLogger.info("[HANDSHAKE] Preparação expirada pela API (%s) — partida %s cancelada." % [expired_id, failed_id])


func _handle_opponent_gone_during_preparation(event_name: String) -> void:
	if _pending_game_id.is_empty() or not _started_game_id.is_empty():
		return
	var failed_id := _pending_game_id
	_reset_handshake()
	preparation_failed.emit(failed_id, "opponent_left")
	AppLogger.debug("[HANDSHAKE] %s durante a preparação — preparação cancelada." % event_name)


func _message_game_id(message: WebSocketMessage) -> String:
	var from_root := str(message.raw.get("gameId", ""))
	if not from_root.is_empty():
		return from_root
	return str(message.data.get("gameId", ""))


func _reset_handshake() -> void:
	_pending_game_id = ""
	_ready_sent = false
	_started_game_id = ""
	_preparation_deadline = ""


func _handle_matchmaking(message: WebSocketMessage) -> void:
	var status := message.get_string("status")

	if status.is_empty():
		error.emit("Missing matchmaking status.")
		return

	if status != STATUS_FOUND:
		return

	var players_variant = message.data.get("players", [])

	if not players_variant is Array:
		error.emit("Invalid matchmaking payload.")
		return

	var players: Array = players_variant
	var me := _current_user_provider.current_user()

	if me == null:
		error.emit("Authenticated user not found.")
		return

	var opponent: MatchmakingPlayer = _find_opponent(players, me.id)

	if opponent == null:
		error.emit("Opponent not found.")
		return

	var current_player := MatchmakingPlayer.new(
		me.id,
		me.nickname,
		EquippedAvatar.avatar_asset_path(_local_cosmetics(players, me.id))
	)
	var current_turn_player_id := str(message.data.get("currentTurnPlayerId", ""))

	var found_game_id := message.get_string("gameId")
	if not found_game_id.is_empty() and _started_game_id.is_empty():
		_pending_game_id = found_game_id
		_ready_sent = false
		# Contrato 2.4.0: o FOUNDED traz o prazo de preparação na raiz.
		_preparation_deadline = str(message.raw.get("preparationDeadline", ""))

	match_found.emit(
		MatchmakingFoundEvent.new(
			message.get_string("gameId"),
			current_player,
			opponent,
			current_turn_player_id
		)
	)


func _handle_error(message: WebSocketMessage) -> void:
	var error_message := message.message

	if error_message.is_empty():
		error_message = "Unknown websocket error."

	AppLogger.error(error_message)

	# Erro durante a preparação aborta o handshake (o jogador não pode
	# ficar preso na tela de carregamento); o estado ERROR da UI recebe
	# a mesma mensagem pelo canal existente.
	if not _pending_game_id.is_empty() and _started_game_id.is_empty():
		var failed_id := _pending_game_id
		_reset_handshake()
		preparation_failed.emit(failed_id, "error: %s" % error_message)

	error.emit(error_message)


func _find_opponent(players: Array, my_id: String) -> MatchmakingPlayer:
	for player_variant in players:
		if not player_variant is Dictionary:
			continue

		var player: Dictionary = player_variant
		var id: String = str(player.get("id", ""))

		if id == my_id:
			continue

		return MatchmakingPlayerMapper.to_domain(player)

	return null


func _local_cosmetics(players: Array, my_id: String) -> Array:
	for player_variant in players:
		if not player_variant is Dictionary:
			continue
		var player: Dictionary = player_variant
		if str(player.get("id", "")) != my_id:
			continue
		var cosmetics_variant = player.get("cosmeticsEquipped", [])
		if cosmetics_variant is Array:
			return cosmetics_variant
	return []
