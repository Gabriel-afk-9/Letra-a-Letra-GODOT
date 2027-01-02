extends RefCounted

class_name GameRepository


signal turn_updated(current_turn_player_id: String, turn_ends_at: String)
signal board_updated(board: GameBoard)
signal words_updated(words: Array)
signal players_updated(players: Array)
signal internal_event_received(event: GameInternalEvent)
signal game_over(winner_player_id: String)
signal opponent_disconnected
signal removed_for_inactivity
signal connection_lost(message: String)
signal error(error_code: String, cell_x: int, cell_y: int)
# Handshake de preparação: emitido uma única vez quando a API autoriza o
# início da partida (evento START com o gameId correto), após o flush do
# estado bufferizado durante a preparação.
signal match_started(game_id: String)


func start(game_id: String) -> void:
	push_error("GameRepository.start() must be implemented.")


# Verdadeiro somente após o START da API para este gameId. Enquanto a
# preparação não foi autorizada, nenhuma ação de gameplay deve sair.
func is_match_started() -> bool:
	push_error("GameRepository.is_match_started() must be implemented.")
	return false


# Cancela a preparação (client-side) sem enviar LEFT_GAME: limpa o
# handshake/buffer e volta ao estado idle. Usado quando a preparação
# falha antes de o jogador entrar na partida.
func cancel_preparation() -> void:
	push_error("GameRepository.cancel_preparation() must be implemented.")


func reveal_cell(x: int, y: int) -> void:
	push_error("GameRepository.reveal_cell() must be implemented.")


func use_cell_power(power_id: String, power_type: String, x: int, y: int) -> void:
	push_error("GameRepository.use_cell_power() must be implemented.")


func use_power_on_cell(power_id: String, power_type: String, x: int, y: int) -> void:
	push_error("GameRepository.use_power_on_cell() must be implemented.")


func use_global_power(power_id: String, power_type: String, target_id: String) -> void:
	push_error("GameRepository.use_global_power() must be implemented.")


func use_self_power(power_id: String, power_type: String) -> void:
	push_error("GameRepository.use_self_power() must be implemented.")


func discard_power(power_id: String) -> void:
	push_error("GameRepository.discard_power() must be implemented.")


func leave_game() -> void:
	push_error("GameRepository.leave_game() must be implemented.")


func force_ghost_leave() -> void:
	push_error("GameRepository.force_ghost_leave() must be implemented.")
