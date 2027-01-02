extends MatchmakingRepository
class_name FakeMatchmakingRepository

var _pending_game_id: String = ""
var _started: bool = false
var ready_calls: Array = []
var cancel_called: bool = false

func start_search() -> void:
	searching.emit()

func cancel_search() -> void:
	cancel_called = true
	search_cancelled.emit()

func send_ready(game_id: String) -> void:
	ready_calls.append(game_id)

func pending_game_id() -> String:
	return _pending_game_id

func is_match_started() -> bool:
	return _started

func set_pending_game_id(game_id: String) -> void:
	_pending_game_id = game_id

func emit_match_found(event: MatchmakingFoundEvent) -> void:
	_pending_game_id = event.game_id
	match_found.emit(event)

func emit_match_started(game_id: String) -> void:
	_started = true
	match_started.emit(game_id)

func emit_preparation_failed(game_id: String, reason: String) -> void:
	preparation_failed.emit(game_id, reason)

func emit_error(message: String) -> void:
	error.emit(message)

var deadline_value: String = ""

func preparation_deadline() -> String:
	return deadline_value
