extends Control
class_name MatchmakingScreen

# Cena da partida pré-instanciada durante o handshake de preparação.
const GAME_SCENE_PATH := "res://features/game/presentation/views/game_screen.tscn"

@onready var cancel_button: Button = $MarginContainer/MainLayout/CenterPanel/MarginContainer/ContentVBox/CancelButton

@onready var my_player_card = $MarginContainer/MainLayout/CenterPanel/MarginContainer/ContentVBox/PlayersContainer/MyPlayerCard
@onready var opponent_player_card = $MarginContainer/MainLayout/CenterPanel/MarginContainer/ContentVBox/PlayersContainer/OpponentPlayerCard

@onready var status_label: Label = $MarginContainer/MainLayout/CenterPanel/MarginContainer/ContentVBox/StatusLabel

var _view_model: MatchmakingViewModel
var _prebuilt_game: GameScreen = null
var _preparing_game_id: String = ""


func _ready() -> void:
	MatchmakingFactory.bind(self)


func setup(view_model: MatchmakingViewModel) -> void:
	_view_model = view_model

	_connect_view_model()
	_update_local_player()
	_update_ui_for_state(MatchmakingViewModel.MatchmakingState.IDLE)

	_view_model.start_search()



func _connect_view_model() -> void:
	if not _view_model.state_changed.is_connected(_on_state_changed):
		_view_model.state_changed.connect(_on_state_changed)

	if not _view_model.opponent_found.is_connected(_on_opponent_found):
		_view_model.opponent_found.connect(_on_opponent_found)

	if not _view_model.error_changed.is_connected(_on_error_changed):
		_view_model.error_changed.connect(_on_error_changed)

	if not cancel_button.pressed.is_connected(_on_cancel_button_pressed):
		cancel_button.pressed.connect(_on_cancel_button_pressed)

	if _view_model.has_signal("prepare_game_scene") and not _view_model.prepare_game_scene.is_connected(_on_prepare_game_scene):
		_view_model.prepare_game_scene.connect(_on_prepare_game_scene)

	if _view_model.has_signal("present_prepared_scene") and not _view_model.present_prepared_scene.is_connected(_on_present_prepared_scene):
		_view_model.present_prepared_scene.connect(_on_present_prepared_scene)

	if _view_model.has_signal("preparation_aborted") and not _view_model.preparation_aborted.is_connected(_on_preparation_aborted):
		_view_model.preparation_aborted.connect(_on_preparation_aborted)



func _on_state_changed(state: MatchmakingViewModel.MatchmakingState) -> void:
	_update_ui_for_state(state)


func _on_opponent_found(event: MatchmakingFoundEvent) -> void:
	opponent_player_card.show_opponent(
		event.opponent.nickname,
		_view_model.opponent_avatar(event)
	)
	opponent_player_card.set_frame_texture(_view_model.opponent_frame(event))
	opponent_player_card.set_banner_texture(_view_model.opponent_banner(event))


func _on_error_changed(message: String) -> void:
	if message.is_empty():
		return

	if message.to_lower().contains("already in a game"):
		status_label.text = "Você ainda está em partida. Saindo..."
		cancel_button.text = "SAIR DA PARTIDA"
		cancel_button.show()
		cancel_button.disabled = false
		if cancel_button.pressed.is_connected(_on_cancel_button_pressed):
			cancel_button.pressed.disconnect(_on_cancel_button_pressed)
		if not cancel_button.pressed.is_connected(_on_force_leave_pressed):
			cancel_button.pressed.connect(_on_force_leave_pressed)
		return

	status_label.text = message



func _update_ui_for_state(state: MatchmakingViewModel.MatchmakingState) -> void:
	match state:
		MatchmakingViewModel.MatchmakingState.IDLE:
			cancel_button.hide()
			cancel_button.disabled = true
			status_label.text = "Pronto para jogar"
			opponent_player_card.clear()

		MatchmakingViewModel.MatchmakingState.SEARCHING:
			cancel_button.show()
			cancel_button.disabled = false
			status_label.text = "Procurando adversário..."
			opponent_player_card.show_searching()

		MatchmakingViewModel.MatchmakingState.FOUND:
			cancel_button.show()
			cancel_button.disabled = true
			status_label.text = "Oponente encontrado!"

		MatchmakingViewModel.MatchmakingState.PREPARING:
			cancel_button.show()
			cancel_button.disabled = true
			status_label.text = "Preparando partida..."

		MatchmakingViewModel.MatchmakingState.WAITING_START:
			cancel_button.show()
			cancel_button.disabled = true
			status_label.text = "Aguardando o adversário ficar pronto..."

		MatchmakingViewModel.MatchmakingState.CONNECTING:
			cancel_button.show()
			cancel_button.disabled = true
			status_label.text = "Iniciando partida..."

		MatchmakingViewModel.MatchmakingState.ERROR:
			cancel_button.show()
			cancel_button.disabled = false
			opponent_player_card.clear()


func _update_local_player() -> void:
	my_player_card.show_local(
		_view_model.current_player_nickname(),
		_view_model.current_player_avatar()
	)
	my_player_card.set_frame_texture(_view_model.current_player_frame())
	my_player_card.set_banner_texture(_view_model.current_player_banner())


func _on_cancel_button_pressed() -> void:
	_view_model.cancel_search()


func _on_force_leave_pressed() -> void:
	cancel_button.disabled = true
	cancel_button.text = "SAINDO..."
	status_label.text = "Saindo da partida anterior..."
	if cancel_button.pressed.is_connected(_on_force_leave_pressed):
		cancel_button.pressed.disconnect(_on_force_leave_pressed)
	if not cancel_button.pressed.is_connected(_on_cancel_button_pressed):
		cancel_button.pressed.connect(_on_cancel_button_pressed)
	_view_model.force_leave_and_retry()


# --- Handshake: preparação da cena da partida em segundo plano ---

func _on_prepare_game_scene(event: MatchmakingFoundEvent) -> void:
	_prepare_game_scene(event)


func _prepare_game_scene(event: MatchmakingFoundEvent) -> void:
	# Descarta qualquer prévia de uma partida anterior (ex.: retry).
	_discard_prebuilt_game()

	# O payload continua sendo a fonte do GameFactory.bind() dentro da
	# cena preparada — mesmo mecanismo usado na navegação normal.
	ServiceRegistry.pending_navigation_payload().set_payload(event)
	_preparing_game_id = event.game_id

	var packed := load(GAME_SCENE_PATH) as PackedScene
	if packed == null:
		_view_model.notify_scene_failed("scene_load_failed")
		return

	var game := packed.instantiate() as GameScreen
	if game == null:
		_view_model.notify_scene_failed("scene_instantiate_failed")
		return

	_prebuilt_game = game

	# Filha da raiz (fora da cena de matchmaking): sobrevive ao
	# change_scene e pode ser apresentada sem remontar. Oculta e sem
	# processar input enquanto a preparação não é autorizada.
	game.hide()
	game.set_process_input(false)

	# Captura o sinal ready ANTES do add_child: como a raiz já está dentro
	# da árvore, o add_child dispara o _ready da cena de forma síncrona e
	# aguardar o sinal DEPOIS disso esperaria para sempre por um evento já
	# emitido (o READY nunca sairia e o jogador travaria aqui).
	var ready_captured: Array[bool] = [game.is_node_ready()]
	if not ready_captured[0]:
		game.ready.connect(func() -> void: ready_captured[0] = true, CONNECT_ONE_SHOT)
	get_tree().root.add_child(game)

	# Aguarda o _ready da cena (tabuleiro 10×10, HUD, conexões) concluir.
	# O laço é limitado: se o _ready nunca completar dentro do prazo, a
	# preparação falha pelo watchdog do viewmodel em vez de travar.
	var ready_wait_frames := 0
	while not ready_captured[0] and ready_wait_frames < 180:
		await get_tree().process_frame
		ready_wait_frames += 1
		if not is_instance_valid(game) or _prebuilt_game != game:
			return
		if _preparing_game_id != event.game_id:
			return
	if not ready_captured[0]:
		_view_model.notify_scene_failed("scene_ready_timeout")
		return

	if not is_instance_valid(game) or _prebuilt_game != game:
		return
	if _preparing_game_id != event.game_id:
		return

	if not game.is_prepared():
		_view_model.notify_scene_failed("scene_not_prepared")
		return

	# Dá um frame de respiro para layouts deferidos (responsivo) antes
	# de declarar a cena pronta — o READY só sai daqui em diante.
	await get_tree().process_frame

	if not is_instance_valid(game) or _prebuilt_game != game:
		return
	if _preparing_game_id != event.game_id:
		return

	_view_model.notify_scene_prepared()


func _on_present_prepared_scene() -> void:
	var game := _prebuilt_game
	_prebuilt_game = null
	_preparing_game_id = ""
	if game == null or not is_instance_valid(game):
		# Fallback: volta ao fluxo clássico de navegação.
		ServiceRegistry.navigation_service().go_to(AppRoutes.GAME)
		return

	game.show()
	game.set_process_input(true)
	ServiceRegistry.navigation_service().present_prebuilt(game)


func _on_preparation_aborted(game_id: String, _reason: String) -> void:
	if game_id.is_empty() or _preparing_game_id == game_id or _prebuilt_game != null:
		_discard_prebuilt_game()
	_preparing_game_id = ""


func _discard_prebuilt_game() -> void:
	if _prebuilt_game != null and is_instance_valid(_prebuilt_game):
		var game := _prebuilt_game
		_prebuilt_game = null
		if game.has_method("abort_preparation"):
			game.call("abort_preparation")
		if game.get_parent() != null:
			game.get_parent().remove_child(game)
		game.queue_free()
	_preparing_game_id = ""


func _exit_tree() -> void:
	# Saída da tela de matchmaking sem apresentação (ex.: cancelamento):
	# libera a cena pré-construída sem leave_game de uma partida que
	# nunca começou (o abort_preparation já cuidou do VM).
	_discard_prebuilt_game()
