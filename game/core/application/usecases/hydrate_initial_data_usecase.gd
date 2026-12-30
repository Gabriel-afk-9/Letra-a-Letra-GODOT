extends RefCounted
class_name HydrateInitialDataUseCase

# Hidrata o InitialDataStore a partir do arquivo de cache local para
# o usuário da sessão atual. Só preenche grupos ainda vazios na
# memória: dados já buscados nesta sessão nunca são sobrescritos por
# um snapshot mais antigo. Retorna true quando algo foi aplicado.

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

	var cache: InitialDataCache = _repository.load_cached()
	if cache == null or cache.user_id != session_user.id:
		return false

	var applied := false
	if cache.has_profile and not _data_store.is_profile_loaded() and cache.user != null:
		_data_store.set_user(cache.user)
		applied = true
	if cache.has_shop and not _data_store.is_shop_loaded():
		_data_store.set_offers(cache.offers)
		applied = true
	if cache.has_inventory and not _data_store.is_inventory_loaded():
		_data_store.set_inventory(cache.inventory)
		applied = true
	if cache.has_friends and not _data_store.is_friends_loaded():
		_data_store.set_friends(cache.friends, cache.friends_page, cache.friends_total_pages, cache.friends_total_elements)
		_data_store.set_pending(cache.pending)
		_data_store.set_sent(cache.sent)
		_data_store.mark_friends_loaded()
		applied = true
	return applied
