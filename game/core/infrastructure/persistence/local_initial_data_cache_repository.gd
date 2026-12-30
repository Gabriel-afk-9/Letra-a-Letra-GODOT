extends InitialDataCacheRepository
class_name LocalInitialDataCacheRepository

var _storage: InitialDataCacheStorage


func _init(storage: InitialDataCacheStorage = null) -> void:
	_storage = storage if storage != null else InitialDataCacheStorage.new()


func save(cache: InitialDataCache) -> bool:
	return _storage.save_cache(cache)


func load_cached() -> InitialDataCache:
	return _storage.load_cache()


func clear() -> bool:
	return _storage.clear()
