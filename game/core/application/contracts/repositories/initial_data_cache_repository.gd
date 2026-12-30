extends RefCounted
class_name InitialDataCacheRepository

# Contrato do cache persistente dos dados iniciais (perfil, loja,
# inventário e amigos). Telas e viewmodels não conhecem o sistema de
# arquivos; o conteúdo é um snapshot por usuário (user_id) e nunca
# inclui credenciais.


func save(cache: InitialDataCache) -> bool:
	assert(false, "Must be implemented.")
	return false


func load_cached() -> InitialDataCache:
	assert(false, "Must be implemented.")
	return null


func clear() -> bool:
	assert(false, "Must be implemented.")
	return false
