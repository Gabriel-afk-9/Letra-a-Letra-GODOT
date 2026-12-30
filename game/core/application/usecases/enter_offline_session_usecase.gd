extends RefCounted
class_name EnterOfflineSessionUseCase

# Entrada OFFLINE: carrega o último playerData válido do cache local,
# publica no InitialDataStore (para a Home exibir) e fixa a sessão
# como OFFLINE. Retorna null quando não há cache utilizável — nesse
# caso quem chamou deve seguir o fluxo normal (erro no login).
# Nunca navega por conta própria: a view decide o destino.

var _player_data_repository: PlayerDataRepository
var _session_store
var _data_store: InitialDataStore
var _hydrate_usecase: HydrateInitialDataUseCase = null


func _init(
	player_data_repository: PlayerDataRepository,
	session_store,
	data_store: InitialDataStore,
	hydrate_usecase: HydrateInitialDataUseCase = null
) -> void:
	_player_data_repository = player_data_repository
	_session_store = session_store
	_data_store = data_store
	_hydrate_usecase = hydrate_usecase


func execute() -> User:
	if _player_data_repository == null or _data_store == null:
		return null
	var data: PlayerData = _player_data_repository.load_cached()
	if data == null or not data.is_valid():
		return null
	var user: User = data.to_user()
	if user == null:
		return null
	if _session_store != null and _session_store.has_method("set_online"):
		_session_store.set_online(false)
	_data_store.set_user(user)
	# Completa os demais grupos (loja/inventário/amigos) a partir do
	# arquivo de cache, quando disponível para este usuário.
	if _hydrate_usecase != null:
		_hydrate_usecase.execute()
	return user
