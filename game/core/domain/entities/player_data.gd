extends RefCounted
class_name PlayerData

# Snapshot local dos dados do jogador obtidos da API. Funciona como cache
# persistente para futuras funcionalidades offline e não é fonte de verdade.
# Não inclui token, senha, e-mail nem qualquer credencial.

var player_id: String = ""
var nickname: String = ""
var level: int = 0
var experience: int = 0
var coins: int = 0
var gems: int = 0
var total_wins: int = 0
var win_streak: int = 0
var total_matches: int = 0
var ranking_points: int = 0
var has_banner: bool = false
var equipped_avatar: String = ""
var equipped_frame: String = ""
var equipped_banner: String = ""
var updated_at: int = 0


static func from_user(user: User) -> PlayerData:
	if user == null:
		return null
	var data := PlayerData.new()
	data.player_id = user.id
	data.nickname = user.nickname
	data.level = user.level
	data.experience = user.experience
	data.coins = user.coins
	data.gems = user.gems
	data.total_wins = user.total_wins
	data.win_streak = user.win_streak
	data.total_matches = user.total_matches
	data.ranking_points = user.ranking_points
	data.has_banner = user.has_banner
	data.equipped_avatar = user.equipped_avatar
	data.equipped_frame = user.equipped_frame
	data.equipped_banner = user.equipped_banner
	data.updated_at = int(Time.get_unix_time_from_system())
	return data


# Reconstrói o User para telas a partir do snapshot local (entrada
# OFFLINE). O e-mail é omitido de propósito: o cache nunca armazena
# credenciais/dados pessoais além do necessário.
func to_user() -> User:
	if not is_valid():
		return null
	return User.new(
		player_id, "", nickname, level, experience, coins, gems,
		total_wins, win_streak, total_matches, ranking_points,
		has_banner, equipped_avatar, equipped_frame, equipped_banner
	)


func is_valid() -> bool:
	if player_id.strip_edges().is_empty():
		return false
	if nickname.strip_edges().is_empty():
		return false
	return true
