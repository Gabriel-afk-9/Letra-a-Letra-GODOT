extends RefCounted
class_name CachePlayerDataUseCase

# Persiste o cache local do jogador após um carregamento bem-sucedido da API.
# Retorna false em qualquer falha, sem interromper o fluxo que o chamou.

var _repository: PlayerDataRepository


func _init(repository: PlayerDataRepository) -> void:
	_repository = repository


func execute(user: User) -> bool:
	if _repository == null:
		return false
	var data := PlayerData.from_user(user)
	if data == null or not data.is_valid():
		return false
	if not _repository.save(data):
		AppLogger.debug("[PlayerData] não foi possível salvar o cache local.")
		return false
	return true
