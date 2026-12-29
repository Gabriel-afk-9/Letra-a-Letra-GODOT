extends PlayerDataRepository
class_name LocalPlayerDataRepository

var _storage: PlayerDataStorage


func _init(storage: PlayerDataStorage = null) -> void:
	_storage = storage if storage != null else PlayerDataStorage.new()


func save(player_data: PlayerData) -> bool:
	return _storage.save_data(player_data)


func load_cached() -> PlayerData:
	return _storage.load_data()


func clear() -> bool:
	return _storage.clear()
