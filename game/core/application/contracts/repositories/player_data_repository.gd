extends RefCounted
class_name PlayerDataRepository

# Contrato do cache local do jogador. As telas e viewmodels não conhecem
# o sistema de arquivos; uma futura funcionalidade offline pode ler os
# últimos dados conhecidos via load_cached().


func save(player_data: PlayerData) -> bool:
	assert(false, "Must be implemented.")
	return false


func load_cached() -> PlayerData:
	assert(false, "Must be implemented.")
	return null


func clear() -> bool:
	assert(false, "Must be implemented.")
	return false
