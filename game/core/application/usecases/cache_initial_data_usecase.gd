extends RefCounted
class_name CacheInitialDataUseCase

# Persiste no arquivo local o estado atual do InitialDataStore após
# respostas bem-sucedidas da API. A guarda user_id evita que dados de
# um usuário vazem para a sessão de outro no mesmo dispositivo.
# Retorna false em qualquer falha, sem interromper o fluxo que chamou.

var _repository: InitialDataCacheRepository
var _data_store: InitialDataStore
var _session_store


func _init(repository: InitialDataCacheRepository, data_store: InitialDataStore, session_store) -> void:
	_repository = repository
	_data_store = data_store
	_session_store = session_store


func execute() -> bool:
	if _repository == null or _data_store == null or _session_store == null:
		return false

	var session_user: User = _session_store.get_user() if _session_store.has_method("get_user") else null
	if session_user == null or session_user.id.strip_edges().is_empty():
		return false

	var cache := InitialDataCache.new()
	cache.user_id = session_user.id
	cache.updated_at = int(Time.get_unix_time_from_system())

	if _data_store.is_profile_loaded() and _data_store.get_user() != null:
		if _data_store.get_user().id != session_user.id:
			return false
		cache.user = _data_store.get_user()
		cache.has_profile = true
	if _data_store.is_shop_loaded():
		cache.offers = _data_store.get_offers()
		cache.has_shop = true
	if _data_store.is_inventory_loaded():
		cache.inventory = _data_store.get_inventory()
		cache.has_inventory = true
	if _data_store.is_friends_loaded():
		cache.friends = _data_store.get_friends()
		cache.pending = _data_store.get_pending()
		cache.sent = _data_store.get_sent()
		cache.friends_page = _data_store.get_friends_page()
		cache.friends_total_pages = _data_store.get_friends_total_pages()
		cache.friends_total_elements = _data_store.get_friends_total_elements()
		cache.has_friends = true

	if not cache.has_profile and not cache.has_shop and not cache.has_inventory and not cache.has_friends:
		return false
	if not _repository.save(cache):
		AppLogger.debug("[InitialData] não foi possível salvar o cache local.")
		return false
	return true


func clear_cache() -> bool:
	if _repository == null:
		return false
	return _repository.clear()
