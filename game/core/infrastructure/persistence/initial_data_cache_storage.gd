extends RefCounted
class_name InitialDataCacheStorage

# Leitura e escrita do cache dos dados iniciais em user://. Nunca
# lança: qualquer falha de I/O resulta em false/null para não afetar
# o fluxo online (mesmo contrato do PlayerDataStorage).

const DEFAULT_PATH := "user://initial_cache.json"
const TEMP_SUFFIX := ".tmp"

var _path: String


func _init(path: String = DEFAULT_PATH) -> void:
	_path = path


func path() -> String:
	return _path


func exists() -> bool:
	return FileAccess.file_exists(_path)


func save_cache(cache: InitialDataCache) -> bool:
	# Serializa antes de tocar no arquivo: um payload inválido nunca
	# sobrescreve o arquivo válido existente.
	var text := InitialDataCacheSerializer.encode(cache)
	if text.is_empty():
		return false

	var temp_path := _path + TEMP_SUFFIX
	if not _write_text(temp_path, text):
		_remove(temp_path)
		return false
	if not _move(temp_path, _path):
		_remove(temp_path)
		return false
	return true


func load_cache() -> InitialDataCache:
	if not exists():
		return null
	var text := _read_text(_path)
	if text.strip_edges().is_empty():
		return null
	return InitialDataCacheSerializer.decode(text)


func clear() -> bool:
	if not exists():
		return true
	return _remove(_path)


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var text := file.get_as_text()
	file.close()
	return text


func _write_text(path: String, text: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.flush()
	var error := file.get_error()
	file.close()
	return error == OK


func _move(from_path: String, to_path: String) -> bool:
	var absolute_from := ProjectSettings.globalize_path(from_path)
	var absolute_to := ProjectSettings.globalize_path(to_path)
	if DirAccess.rename_absolute(absolute_from, absolute_to) == OK:
		return true
	# Alguns sistemas não substituem o destino automaticamente.
	if FileAccess.file_exists(to_path) and _remove(to_path):
		return DirAccess.rename_absolute(absolute_from, absolute_to) == OK
	return false


func _remove(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return true
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK
