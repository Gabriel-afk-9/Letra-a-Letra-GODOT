extends RefCounted

class_name MatchmakingRepository


signal searching
signal search_cancelled
signal match_found(event: MatchmakingFoundEvent)
signal match_started(game_id: String)
signal preparation_failed(game_id: String, reason: String)
signal error(message: String)


func start_search() -> void:
	push_error("MatchmakingRepository.start_search() must be implemented.")


func cancel_search() -> void:
	push_error("MatchmakingRepository.cancel_search() must be implemented.")


# Envia o READY da preparação local para a API. Idempotente: chamadas
# repetidas para o mesmo game_id não reenviam a mensagem.
func send_ready(game_id: String) -> void:
	push_error("MatchmakingRepository.send_ready() must be implemented.")


# Game da preparação em andamento ("" quando não há preparação ativa).
func pending_game_id() -> String:
	push_error("MatchmakingRepository.pending_game_id() must be implemented.")
	return ""


# Verdadeiro somente após o START da API para o game_id da preparação.
func is_match_started() -> bool:
	push_error("MatchmakingRepository.is_match_started() must be implemented.")
	return false


# Deadline de preparação informado pela API no FOUNDED (ISO-8601), ou ""
# quando a API não informou. O cliente usa como limite do watchdog de
# espera pelo START em vez de um timeout fixo cego.
func preparation_deadline() -> String:
	push_error("MatchmakingRepository.preparation_deadline() must be implemented.")
	return ""
