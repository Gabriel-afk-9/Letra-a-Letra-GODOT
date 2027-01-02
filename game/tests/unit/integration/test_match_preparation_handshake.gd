extends GutTest

# Referências explícitas por caminho: o import de scripts de teste
# (class_name) nem sempre está disponível no modo headless do GUT.
const FakeWS := preload("res://tests/helpers/fake_websocket_client.gd")
const FakeProvider := preload("res://tests/helpers/fake_current_user_provider.gd")
const FakeGameRepo := preload("res://tests/helpers/fake_game_repository.gd")
const FakeMatchRepo := preload("res://tests/helpers/fake_matchmaking_repository.gd")

var _fake_ws: FakeWebSocketClient
var _fake_provider: FakeCurrentUserProvider

func before_each() -> void:
	_fake_ws = FakeWS.new()
	_fake_provider = FakeProvider.new()
	_fake_provider.set_user("me", "Eu")

func after_each() -> void:
	if _fake_ws != null:
		_fake_ws.free()
		_fake_ws = null

func _mark_logged_errors_handled() -> void:
	# Marca como tratados os push_error de AppLogger registrados pelo
	# error tracker do GUT neste teste (evita falha por log esperado).
	# GutUtils.get_error_tracker() é o mesmo singleton usado pelo runner.
	var tracker = GutUtils.get_error_tracker()
	if tracker == null:
		return
	for err_variant in tracker.get_current_test_errors():
		var err = err_variant
		if err != null and str(err.code).contains("[ERROR]"):
			err.handled = true


func _founded_msg(game_id: String) -> WebSocketMessage:
	return WebSocketMessage.from_dictionary({
		"event": "MATCHMAKING_GAME",
		"status": "FOUNDED",
		"gameId": game_id,
		"data": {
			"players": [
				{"id": "me", "nickname": "Eu"},
				{"id": "opp", "nickname": "Adv"}
			],
			"currentTurnPlayerId": "me"
		}
	})

func test_ready_sent_once_and_idempotent() -> void:
	var repo := RemoteMatchmakingRepository.new(_fake_ws, _fake_provider)
	repo._on_message_received(_founded_msg("g1"))
	assert_eq(repo.pending_game_id(), "g1")

	repo.send_ready("g1")
	repo.send_ready("g1")
	repo.send_ready("g1")

	assert_eq(_fake_ws.count_sent("READY"), 1)
	assert_eq(str(_fake_ws.sent_messages[0].get("gameId", "")), "g1")

func test_ready_ignored_for_other_game() -> void:
	var repo := RemoteMatchmakingRepository.new(_fake_ws, _fake_provider)
	repo._on_message_received(_founded_msg("g1"))

	repo.send_ready("outra")
	assert_eq(_fake_ws.count_sent("READY"), 0)

func test_start_before_ready_without_game_id_ignored() -> void:
	var repo := RemoteMatchmakingRepository.new(_fake_ws, _fake_provider)
	repo._on_message_received(_founded_msg("g1"))
	watch_signals(repo)

	var start := WebSocketMessage.from_dictionary({"event": "START"})
	repo._on_message_received(start)

	assert_false(repo.is_match_started())
	assert_signal_not_emitted(repo, "match_started")

func test_start_with_game_id_without_ready_is_accepted() -> void:
	# Contrato tolerante: START com o gameId correto confirma mesmo se o
	# READY local não foi registrado (ex.: eco/perda de estado).
	var repo := RemoteMatchmakingRepository.new(_fake_ws, _fake_provider)
	repo._on_message_received(_founded_msg("g1"))
	watch_signals(repo)

	var start := WebSocketMessage.from_dictionary({
		"event": "START",
		"gameId": "g1"
	})
	repo._on_message_received(start)

	assert_true(repo.is_match_started())
	assert_signal_emitted(repo, "match_started")
	assert_eq(repo.pending_game_id(), "")

func test_start_wrong_game_ignored() -> void:
	var repo := RemoteMatchmakingRepository.new(_fake_ws, _fake_provider)
	repo._on_message_received(_founded_msg("g1"))
	watch_signals(repo)

	var start := WebSocketMessage.from_dictionary({
		"event": "START",
		"gameId": "partida-antiga"
	})
	repo._on_message_received(start)

	assert_false(repo.is_match_started())
	assert_signal_not_emitted(repo, "match_started")
	assert_eq(repo.pending_game_id(), "g1")

func test_duplicate_start_ignored() -> void:
	var repo := RemoteMatchmakingRepository.new(_fake_ws, _fake_provider)
	repo._on_message_received(_founded_msg("g1"))
	repo.send_ready("g1")
	watch_signals(repo)

	var start := WebSocketMessage.from_dictionary({
		"event": "START",
		"gameId": "g1"
	})
	repo._on_message_received(start)
	repo._on_message_received(start)

	assert_true(repo.is_match_started())
	assert_signal_emitted(repo, "match_started")
	assert_eq(get_signal_emit_count(repo, "match_started"), 1)

func test_late_start_without_pending_ignored() -> void:
	var repo := RemoteMatchmakingRepository.new(_fake_ws, _fake_provider)
	watch_signals(repo)

	var start := WebSocketMessage.from_dictionary({
		"event": "START",
		"gameId": "g1"
	})
	repo._on_message_received(start)

	assert_false(repo.is_match_started())
	assert_signal_not_emitted(repo, "match_started")

func test_error_during_preparation_emits_preparation_failed() -> void:
	var repo := RemoteMatchmakingRepository.new(_fake_ws, _fake_provider)
	repo._on_message_received(_founded_msg("g1"))
	watch_signals(repo)
	# AppLogger.error usa push_error, que o GUT trata como falha de teste;
	# marcamos o erro rastreado como tratado após o recebimento. O erro
	# esperado é "[ERROR] handshake_error_probe" (logger.gd).
	var err := WebSocketMessage.from_dictionary({
		"event": "ERROR",
		"message": "handshake_error_probe"
	})
	repo._on_message_received(err)
	_mark_logged_errors_handled()

	assert_signal_emitted(repo, "preparation_failed")
	assert_eq(repo.pending_game_id(), "")

func test_disconnect_during_preparation_emits_preparation_failed() -> void:
	var repo := RemoteMatchmakingRepository.new(_fake_ws, _fake_provider)
	repo._on_message_received(_founded_msg("g1"))
	watch_signals(repo)

	repo._on_disconnected()

	assert_signal_emitted(repo, "preparation_failed")
	assert_eq(repo.pending_game_id(), "")

func test_opponent_leave_during_preparation_emits_preparation_failed() -> void:
	var repo := RemoteMatchmakingRepository.new(_fake_ws, _fake_provider)
	repo._on_message_received(_founded_msg("g1"))
	watch_signals(repo)

	var leave := WebSocketMessage.from_dictionary({
		"event": "PARTICIPANT_LEAVE"
	})
	repo._on_message_received(leave)

	assert_signal_emitted(repo, "preparation_failed")

# --- Contrato 2.4.0 confirmado por probe ao vivo ---

func test_founded_captures_preparation_deadline() -> void:
	var repo := RemoteMatchmakingRepository.new(_fake_ws, _fake_provider)
	var msg := _founded_msg("g1")
	msg.raw["preparationDeadline"] = "2027-01-02T11:52:37.978500Z"
	repo._on_message_received(msg)

	assert_eq(repo.preparation_deadline(), "2027-01-02T11:52:37.978500Z")

func test_preparation_expired_emits_preparation_failed() -> void:
	var repo := RemoteMatchmakingRepository.new(_fake_ws, _fake_provider)
	repo._on_message_received(_founded_msg("g1"))
	repo.send_ready("g1")
	watch_signals(repo)

	var expired := WebSocketMessage.from_dictionary({
		"event": "PREPARATION_EXPIRED",
		"gameId": "g1",
		"reason": "TIMEOUT"
	})
	repo._on_message_received(expired)

	assert_signal_emitted(repo, "preparation_failed")
	assert_eq(repo.pending_game_id(), "")
	assert_false(repo.is_match_started())

func test_preparation_expired_other_game_ignored() -> void:
	var repo := RemoteMatchmakingRepository.new(_fake_ws, _fake_provider)
	repo._on_message_received(_founded_msg("g1"))
	watch_signals(repo)

	var expired := WebSocketMessage.from_dictionary({
		"event": "PREPARATION_EXPIRED",
		"gameId": "outra-partida",
		"reason": "TIMEOUT"
	})
	repo._on_message_received(expired)

	assert_signal_not_emitted(repo, "preparation_failed")
	assert_eq(repo.pending_game_id(), "g1")

func test_game_repo_preparation_expired_before_start_aborts() -> void:
	var repo := RemoteGameRepository.new(_fake_ws, _fake_provider)
	repo.start("g1")
	watch_signals(repo)

	var expired := WebSocketMessage.from_dictionary({
		"event": "PREPARATION_EXPIRED",
		"gameId": "g1",
		"reason": "TIMEOUT"
	})
	repo._on_message_received(expired)

	assert_signal_emitted(repo, "connection_lost")
	assert_false(repo.is_match_started())


# --- RemoteGameRepository: buffer até o START, ações bloqueadas ---

func test_game_repo_buffers_until_start() -> void:
	var repo := RemoteGameRepository.new(_fake_ws, _fake_provider)
	repo.start("g1")
	watch_signals(repo)

	var snapshot := WebSocketMessage.from_dictionary({
		"event": "PLAYER_ACTION_RESULT",
		"currentTurnPlayerId": "me",
		"turnEndsAt": "2026-09-04T12:00:00Z",
		"data": {
			"board": [[{"revealed": false, "letter": null}]],
			"words": [],
			"players": []
		}
	})
	repo._on_message_received(snapshot)

	assert_false(repo.is_match_started())
	assert_signal_not_emitted(repo, "board_updated")
	assert_signal_not_emitted(repo, "turn_updated")

	var start := WebSocketMessage.from_dictionary({
		"event": "START",
		"gameId": "g1"
	})
	repo._on_message_received(start)

	assert_true(repo.is_match_started())
	assert_signal_emitted(repo, "board_updated")
	assert_signal_emitted(repo, "turn_updated")
	assert_signal_emitted(repo, "match_started")

func test_game_repo_actions_blocked_before_start() -> void:
	var repo := RemoteGameRepository.new(_fake_ws, _fake_provider)
	repo.start("g1")

	repo.reveal_cell(0, 0)
	repo.use_self_power("p1", "FREEZE")

	assert_eq(_fake_ws.count_sent("PLAYER_ACTION"), 0)

	var start := WebSocketMessage.from_dictionary({
		"event": "START",
		"gameId": "g1"
	})
	repo._on_message_received(start)

	repo.reveal_cell(1, 1)
	assert_eq(_fake_ws.count_sent("PLAYER_ACTION"), 1)

func test_game_repo_duplicate_and_wrong_start_ignored() -> void:
	var repo := RemoteGameRepository.new(_fake_ws, _fake_provider)
	repo.start("g1")
	watch_signals(repo)

	var wrong := WebSocketMessage.from_dictionary({
		"event": "START",
		"gameId": "outra-partida"
	})
	repo._on_message_received(wrong)
	assert_false(repo.is_match_started())
	assert_signal_not_emitted(repo, "match_started")

	var start := WebSocketMessage.from_dictionary({
		"event": "START",
		"gameId": "g1"
	})
	repo._on_message_received(start)
	repo._on_message_received(start)

	assert_true(repo.is_match_started())
	assert_eq(get_signal_emit_count(repo, "match_started"), 1)

func test_game_repo_cancel_preparation_clears_buffer_and_lock() -> void:
	var repo := RemoteGameRepository.new(_fake_ws, _fake_provider)
	repo.start("g1")

	var snapshot := WebSocketMessage.from_dictionary({
		"event": "PLAYER_ACTION_RESULT",
		"currentTurnPlayerId": "me",
		"turnEndsAt": "2026-09-04T12:00:00Z",
		"data": {"board": [[{"revealed": false, "letter": null}]]}
	})
	repo._on_message_received(snapshot)

	repo.cancel_preparation()
	assert_false(repo.is_match_started())

	watch_signals(repo)
	var start := WebSocketMessage.from_dictionary({
		"event": "START",
		"gameId": "g1"
	})
	repo._on_message_received(start)
	assert_signal_not_emitted(repo, "board_updated")

# --- MatchmakingViewModel: READY só após preparar; START apresenta ---

func _make_vm() -> Dictionary:
	var repo: RefCounted = FakeMatchRepo.new()
	var provider: FakeCurrentUserProvider = FakeProvider.new()
	provider.set_user("me", "Eu")
	var usecase := MatchmakingUseCase.new(repo, provider)
	var vm := MatchmakingViewModel.new(usecase, NavigationService.new(), PendingNavigationPayload.new())
	return {"repo": repo, "usecase": usecase, "provider": provider, "vm": vm}

func _found_event() -> MatchmakingFoundEvent:
	return MatchmakingFoundEvent.new(
		"g1",
		MatchmakingPlayer.new("me", "Eu"),
		MatchmakingPlayer.new("opp", "Adv")
	)

func test_vm_does_not_send_ready_before_scene_prepared() -> void:
	var ctx: Dictionary = _make_vm()
	var vm: MatchmakingViewModel = ctx["vm"]
	var repo: RefCounted = ctx["repo"]

	repo.emit_match_found(_found_event())
	assert_eq(vm.state(), MatchmakingViewModel.MatchmakingState.PREPARING)
	assert_eq(repo.ready_calls.size(), 0)

	vm.notify_scene_prepared()
	assert_eq(repo.ready_calls.size(), 1)
	assert_eq(str(repo.ready_calls[0]), "g1")
	assert_eq(vm.state(), MatchmakingViewModel.MatchmakingState.WAITING_START)

	vm.notify_scene_prepared()
	assert_eq(repo.ready_calls.size(), 1)

func test_vm_ignores_start_before_ready() -> void:
	var ctx: Dictionary = _make_vm()
	var vm: MatchmakingViewModel = ctx["vm"]
	var repo: RefCounted = ctx["repo"]
	watch_signals(vm)

	repo.emit_match_found(_found_event())
	repo.emit_match_started("g1")

	assert_eq(vm.state(), MatchmakingViewModel.MatchmakingState.PREPARING)
	assert_signal_not_emitted(vm, "present_prepared_scene")

func test_vm_ignores_start_for_other_game() -> void:
	var ctx: Dictionary = _make_vm()
	var vm: MatchmakingViewModel = ctx["vm"]
	var repo: RefCounted = ctx["repo"]
	watch_signals(vm)

	repo.emit_match_found(_found_event())
	vm.notify_scene_prepared()
	repo.emit_match_started("outra")

	assert_eq(vm.state(), MatchmakingViewModel.MatchmakingState.WAITING_START)
	assert_signal_not_emitted(vm, "present_prepared_scene")

func test_vm_presents_prepared_scene_on_start() -> void:
	var ctx: Dictionary = _make_vm()
	var vm: MatchmakingViewModel = ctx["vm"]
	var repo: RefCounted = ctx["repo"]
	watch_signals(vm)

	repo.emit_match_found(_found_event())
	vm.notify_scene_prepared()
	repo.emit_match_started("g1")

	assert_eq(vm.state(), MatchmakingViewModel.MatchmakingState.CONNECTING)
	assert_signal_emitted(vm, "present_prepared_scene")

func test_vm_preparation_failed_goes_to_error() -> void:
	var ctx: Dictionary = _make_vm()
	var vm: MatchmakingViewModel = ctx["vm"]
	var repo: RefCounted = ctx["repo"]
	watch_signals(vm)

	repo.emit_match_found(_found_event())
	repo.emit_preparation_failed("g1", "connection_lost")

	assert_eq(vm.state(), MatchmakingViewModel.MatchmakingState.ERROR)
	assert_signal_emitted(vm, "preparation_aborted")
	assert_signal_not_emitted(vm, "present_prepared_scene")

func test_vm_scene_failure_goes_to_error() -> void:
	var ctx: Dictionary = _make_vm()
	var vm: MatchmakingViewModel = ctx["vm"]
	var repo: RefCounted = ctx["repo"]
	watch_signals(vm)

	repo.emit_match_found(_found_event())
	vm.notify_scene_failed("scene_load_failed")

	assert_eq(vm.state(), MatchmakingViewModel.MatchmakingState.ERROR)
	assert_signal_emitted(vm, "preparation_aborted")

func test_vm_duplicate_start_after_present_ignored() -> void:
	var ctx: Dictionary = _make_vm()
	var vm: MatchmakingViewModel = ctx["vm"]
	var repo: RefCounted = ctx["repo"]
	watch_signals(vm)

	repo.emit_match_found(_found_event())
	vm.notify_scene_prepared()
	repo.emit_match_started("g1")
	repo.emit_match_started("g1")

	assert_eq(get_signal_emit_count(vm, "present_prepared_scene"), 1)

# --- GameViewModel: interações bloqueadas até o START ---

func _make_game_vm() -> Dictionary:
	var repo: FakeGameRepository = FakeGameRepo.new()
	var provider: FakeCurrentUserProvider = FakeProvider.new()
	provider.set_user("me", "Eu")
	var usecase := GameUseCase.new(repo, provider)
	usecase._opponent_id = "opp"
	var vm := GameViewModel.new(usecase, null)
	vm._on_turn_changed("me", "", true)
	return {"repo": repo, "provider": provider, "usecase": usecase, "vm": vm}

func test_game_vm_blocks_input_until_started() -> void:
	var ctx: Dictionary = _make_game_vm()
	var repo: FakeGameRepository = ctx["repo"]
	var vm: GameViewModel = ctx["vm"]

	repo.match_started_flag = false
	assert_false(vm.is_match_started())

	vm.on_cell_clicked(0, 0)
	assert_eq(repo.last_reveal, Vector2i(-1, -1))

	repo.emit_match_started("g1")
	assert_true(vm.is_match_started())

	vm.on_cell_clicked(0, 0)
	assert_eq(repo.last_reveal, Vector2i(0, 0))

func test_game_vm_power_selection_blocked_until_started() -> void:
	var ctx: Dictionary = _make_game_vm()
	var repo: FakeGameRepository = ctx["repo"]
	var vm: GameViewModel = ctx["vm"]

	vm._my_inventory = [GamePower.new("id-blind", "BLIND")]
	vm.on_power_clicked("id-blind")
	assert_eq(vm.selected_power_id(), "")

	repo.emit_match_started("g1")
	vm.on_power_clicked("id-blind")
	# BLIND é CELL-scope: após o START o clique arma o poder.
	assert_eq(vm.selected_power_id(), "id-blind")
