extends RefCounted
class_name MatchmakingUseCase


signal searching
signal search_cancelled
signal match_found(event: MatchmakingFoundEvent)
signal match_started(game_id: String)
signal preparation_failed(game_id: String, reason: String)
signal error(message: String)

var _repository: MatchmakingRepository
var _current_user_provider: CurrentUserProvider
var _data_store: InitialDataStore


func _init(repository: MatchmakingRepository, current_user_provider: CurrentUserProvider, data_store: InitialDataStore = null) -> void:
	_repository = repository
	_current_user_provider = current_user_provider
	_data_store = data_store

	_repository.searching.connect(_on_searching)
	_repository.search_cancelled.connect(_on_search_cancelled)
	_repository.match_found.connect(_on_match_found)
	_repository.error.connect(_on_error)
	if _repository.has_signal("match_started"):
		_repository.match_started.connect(_on_match_started)
	if _repository.has_signal("preparation_failed"):
		_repository.preparation_failed.connect(_on_preparation_failed)



func start_search() -> void:
	_repository.start_search()


func cancel_search() -> void:
	_repository.cancel_search()


# READY do handshake: chamado pelo viewmodel apenas após a cena da
# partida estar preparada. Idempotente no repositório.
func send_ready(game_id: String) -> void:
	if _repository.has_method("send_ready"):
		_repository.send_ready(game_id)


func pending_game_id() -> String:
	if _repository.has_method("pending_game_id"):
		return _repository.pending_game_id()
	return ""


func is_match_started() -> bool:
	if _repository.has_method("is_match_started"):
		return _repository.is_match_started()
	return false


# Prazo de preparação (ISO-8601) informado pela API no FOUNDED.
func preparation_deadline() -> String:
	if _repository.has_method("preparation_deadline"):
		return _repository.preparation_deadline()
	return ""


func current_player_nickname() -> String:
	var user := _current_user_provider.current_user()
	return user.nickname if user != null else ""


func current_player_avatar_path() -> String:
	return current_player_cosmetic_path("AVATAR")


func current_player_cosmetic_path(category: String) -> String:
	var want := category.strip_edges().to_upper()
	if _data_store == null or not _data_store.is_inventory_loaded():
		return ""
	for item_variant in _data_store.get_inventory():
		var item := item_variant as InventoryItem
		if item == null:
			continue
		var path := CosmeticCatalog.asset_path([item], want)
		if not path.is_empty():
			return path
	return ""



func _on_searching() -> void:
	searching.emit()


func _on_search_cancelled() -> void:
	search_cancelled.emit()


func _on_match_found(event: MatchmakingFoundEvent) -> void:
	match_found.emit(event)


func _on_error(message: String) -> void:
	error.emit(message)


func _on_match_started(game_id: String) -> void:
	match_started.emit(game_id)


func _on_preparation_failed(game_id: String, reason: String) -> void:
	preparation_failed.emit(game_id, reason)
