extends BaseViewModel
class_name MatchmakingViewModel

enum MatchmakingState {
	IDLE,
	SEARCHING,
	FOUND,
	PREPARING,
	WAITING_START,
	CONNECTING,
	ERROR
}

signal state_changed(state: MatchmakingState)
signal opponent_found(event: MatchmakingFoundEvent)
# Handshake: a view deve instanciar/configurar a cena da partida em
# segundo plano (oculta) e responder com notify_scene_prepared().
signal prepare_game_scene(event: MatchmakingFoundEvent)
signal present_prepared_scene
signal preparation_aborted(game_id: String, reason: String)

var _state: MatchmakingState = MatchmakingState.IDLE
var _usecase: MatchmakingUseCase
var _navigation: NavigationService
var _pending_navigation_payload: PendingNavigationPayload

# Handshake de preparação: nenhuma etapa pode travar o jogador — os
# watchdogs abaixo garantem saída para o estado ERROR existente. O
# watchdog de espera pelo START é alinhado ao preparationDeadline da API
# (contrato 2.4.0) quando ele está disponível; o fallback cobre o caso
# de a API não informar o prazo.
const PREPARATION_TIMEOUT_SECONDS := 30.0
const START_WAIT_TIMEOUT_SECONDS := 30.0
const PREPARATION_DEADLINE_GRACE_SECONDS := 5.0

var _pending_match: MatchmakingFoundEvent = null
var _scene_ready: bool = false
var _ready_sent: bool = false
var _preparation_generation: int = 0


func _init(usecase: MatchmakingUseCase, navigation: NavigationService, pending_navigation_payload: PendingNavigationPayload) -> void:
	_usecase = usecase
	_navigation = navigation
	_pending_navigation_payload = pending_navigation_payload

	_usecase.searching.connect(_on_searching)
	_usecase.search_cancelled.connect(_on_search_cancelled)
	_usecase.match_found.connect(_on_match_found)
	_usecase.error.connect(_on_error)
	if _usecase.has_signal("match_started"):
		_usecase.match_started.connect(_on_match_started)
	if _usecase.has_signal("preparation_failed"):
		_usecase.preparation_failed.connect(_on_preparation_failed)



func state() -> MatchmakingState:
	return _state
func current_player_nickname() -> String:
	return _usecase.current_player_nickname()


func current_player_avatar() -> Texture2D:
	var assets: EquippableAssetService = ServiceRegistry.avatar_assets()
	var path := _usecase.current_player_avatar_path()
	EquippedAvatar.ensure_downloaded(assets, path)
	return EquippedAvatar.texture_for(assets, path)


func current_player_frame() -> Texture2D:
	var assets: EquippableAssetService = ServiceRegistry.avatar_assets()
	var path := _usecase.current_player_cosmetic_path("FRAME")
	CosmeticAssets.ensure_downloaded(assets, path, "FRAME")
	return CosmeticAssets.texture_if_present(path)


func current_player_banner() -> Texture2D:
	var assets: EquippableAssetService = ServiceRegistry.avatar_assets()
	var path := _usecase.current_player_cosmetic_path("BANNER")
	CosmeticAssets.ensure_downloaded(assets, path, "BANNER")
	return CosmeticAssets.texture_for(assets, path, "BANNER")


func opponent_avatar(event: MatchmakingFoundEvent) -> Texture2D:
	var assets: EquippableAssetService = ServiceRegistry.avatar_assets()
	EquippedAvatar.ensure_downloaded(assets, event.opponent.avatar_asset_path)
	return EquippedAvatar.texture_for(assets, event.opponent.avatar_asset_path)


func opponent_frame(event: MatchmakingFoundEvent) -> Texture2D:
	var assets: EquippableAssetService = ServiceRegistry.avatar_assets()
	var path: String = event.opponent.frame_asset_path if event != null and event.opponent != null else ""
	CosmeticAssets.ensure_downloaded(assets, path, "FRAME")
	return CosmeticAssets.texture_if_present(path)


func opponent_banner(event: MatchmakingFoundEvent) -> Texture2D:
	var assets: EquippableAssetService = ServiceRegistry.avatar_assets()
	var path: String = event.opponent.banner_asset_path if event != null and event.opponent != null else ""
	CosmeticAssets.ensure_downloaded(assets, path, "BANNER")
	return CosmeticAssets.texture_for(assets, path, "BANNER")

func start_search() -> void:
	if _state == MatchmakingState.SEARCHING:
		return
	_clear_error()
	_usecase.start_search()

func cancel_search() -> void:
	_usecase.cancel_search()

var _ghost_retry_count: int = 0
const MAX_GHOST_RETRIES: int = 3

func force_leave_and_retry() -> void:
	var game_repo: GameRepository = ServiceRegistry.game_repository()
	var ws: WebSocketClient = ServiceRegistry.websocket_client()
	if game_repo.has_method("force_ghost_leave"):
		game_repo.force_ghost_leave()
	else:
		game_repo.leave_game()
	ws.disconnect_socket()
	_clear_error()
	_ghost_retry_count += 1
	if _ghost_retry_count > MAX_GHOST_RETRIES:
		_set_error("Não foi possível sair da partida. Voltando ao início.")
		_set_state(MatchmakingState.ERROR)
		await (Engine.get_main_loop() as SceneTree).create_timer(1.5).timeout
		_navigation.go_to(AppRoutes.SHELL)
		return
	await (Engine.get_main_loop() as SceneTree).create_timer(0.8).timeout
	if ws.is_socket_connected():
		ws.disconnect_socket()
		await (Engine.get_main_loop() as SceneTree).create_timer(0.4).timeout
	start_search()

func is_already_in_game_error() -> bool:
	var msg: String = error_message()
	if msg.is_empty():
		return false
	return msg.to_lower().contains("already in a game")



func _set_state(new_state: MatchmakingState) -> void:
	if _state == new_state:
		return
	_state = new_state
	state_changed.emit(new_state)

func _on_searching() -> void:
	_ghost_retry_count = 0
	_set_state(MatchmakingState.SEARCHING)

func _on_search_cancelled() -> void:
	_ghost_retry_count = 0
	_set_state(MatchmakingState.IDLE)
	_navigation.go_to(AppRoutes.SHELL)

func _on_error(message: String) -> void:
	if not message.to_lower().contains("already in a game"):
		_ghost_retry_count = 0
	_set_error(message)
	_set_state(MatchmakingState.ERROR)

func _on_match_found(event: MatchmakingFoundEvent) -> void:
	_set_state(MatchmakingState.FOUND)
	opponent_found.emit(event)

	# Handshake: em vez do atraso fixo anterior, a view prepara a cena
	# da partida em segundo plano e avisa quando ela está pronta; só
	# então enviamos READY e aguardamos o START da API.
	_pending_match = event
	_scene_ready = false
	_ready_sent = false
	_preparation_generation += 1
	var generation := _preparation_generation

	_set_state(MatchmakingState.PREPARING)
	prepare_game_scene.emit(event)
	_watch_preparation(generation)


func notify_scene_prepared() -> void:
	if _state != MatchmakingState.PREPARING:
		return
	_scene_ready = true
	_try_send_ready()


func notify_scene_failed(reason: String = "scene_preparation_failed") -> void:
	if _state != MatchmakingState.PREPARING and _state != MatchmakingState.WAITING_START:
		return
	_fail_preparation(reason)


func _try_send_ready() -> void:
	if _pending_match == null or not _scene_ready or _ready_sent:
		return
	_ready_sent = true
	_usecase.send_ready(_pending_match.game_id)
	_set_state(MatchmakingState.WAITING_START)
	_watch_start_wait()


func _on_match_started(game_id: String) -> void:
	if _state != MatchmakingState.WAITING_START:
		# START fora de ordem (antes do READY ou duplicado) é ignorado:
		# a preparação local ainda não foi concluída.
		AppLogger.debug("[HANDSHAKE] START ignorado fora de WAITING_START (estado=%s)." % str(_state))
		return
	if _pending_match == null or _pending_match.game_id != game_id:
		AppLogger.debug("[HANDSHAKE] START de outra partida ignorado (%s != %s)." % [game_id, str(_pending_match.game_id) if _pending_match != null else ""])
		return
	if not _scene_ready:
		return

	_preparation_generation += 1
	_set_state(MatchmakingState.CONNECTING)
	present_prepared_scene.emit()


func _on_preparation_failed(game_id: String, reason: String) -> void:
	if _pending_match == null or _pending_match.game_id != game_id:
		return
	if _state != MatchmakingState.PREPARING and _state != MatchmakingState.WAITING_START:
		return
	_fail_preparation(reason)


func _fail_preparation(reason: String) -> void:
	var failed_id := _pending_match.game_id if _pending_match != null else ""
	_preparation_generation += 1
	_pending_match = null
	_scene_ready = false
	_ready_sent = false
	preparation_aborted.emit(failed_id, reason)
	_set_error("Falha ao preparar a partida. Tente novamente.")
	_set_state(MatchmakingState.ERROR)


func _watch_preparation(generation: int) -> void:
	await (Engine.get_main_loop() as SceneTree).create_timer(PREPARATION_TIMEOUT_SECONDS).timeout
	if generation != _preparation_generation:
		return
	if _state == MatchmakingState.PREPARING and not _scene_ready:
		_fail_preparation("preparation_timeout")


func _start_wait_seconds() -> float:
	# A API 2.4.0 envia preparationDeadline (ISO-8601 UTC) no FOUNDED; o
	# watchdog usa esse prazo (+grace) para não esperar além do servidor.
	var deadline := _usecase.preparation_deadline()
	if not deadline.is_empty():
		var target_unix := Time.get_unix_time_from_datetime_string(deadline)
		if target_unix > 0.0:
			var remaining := target_unix - Time.get_unix_time_from_system() + PREPARATION_DEADLINE_GRACE_SECONDS
			if remaining > 0.5:
				return remaining
	return START_WAIT_TIMEOUT_SECONDS


func _watch_start_wait(generation: int = -1) -> void:
	var gen := _preparation_generation if generation < 0 else generation
	await (Engine.get_main_loop() as SceneTree).create_timer(_start_wait_seconds()).timeout
	if gen != _preparation_generation:
		return
	if _state == MatchmakingState.WAITING_START:
		_fail_preparation("start_timeout")
