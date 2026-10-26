extends RefCounted
class_name PlayerDataSerializer

# Único ponto de serialização/desserialização do playerdata.
# Qualquer payload inválido, incompatível ou incompleto resulta em null,
# de modo que um arquivo corrompido nunca vira estado da aplicação.

const SCHEMA_VERSION := 1

const SCHEMA_KEY := "schema_version"
const UPDATED_AT_KEY := "updated_at"
const PLAYER_KEY := "player"

const STRING_FIELDS := [
	"id",
	"nickname",
	"equipped_avatar",
	"equipped_frame",
	"equipped_banner",
]

const INT_FIELDS := [
	"level",
	"experience",
	"coins",
	"gems",
	"total_wins",
	"win_streak",
	"total_matches",
	"ranking_points",
]


static func encode(data: PlayerData) -> String:
	if data == null or not data.is_valid():
		return ""
	return JsonSerializer.encode(to_dictionary(data))


static func decode(text: String) -> PlayerData:
	if text.strip_edges().is_empty():
		return null
	return from_dictionary(JsonSerializer.decode(text))


static func to_dictionary(data: PlayerData) -> Dictionary:
	if data == null:
		return {}
	return {
		SCHEMA_KEY: SCHEMA_VERSION,
		UPDATED_AT_KEY: data.updated_at,
		PLAYER_KEY: {
			"id": data.player_id,
			"nickname": data.nickname,
			"level": data.level,
			"experience": data.experience,
			"coins": data.coins,
			"gems": data.gems,
			"total_wins": data.total_wins,
			"win_streak": data.win_streak,
			"total_matches": data.total_matches,
			"ranking_points": data.ranking_points,
			"has_banner": data.has_banner,
			"equipped_avatar": data.equipped_avatar,
			"equipped_frame": data.equipped_frame,
			"equipped_banner": data.equipped_banner,
		},
	}


static func from_dictionary(raw: Dictionary) -> PlayerData:
	if raw.is_empty():
		return null
	if not _is_supported_schema(raw.get(SCHEMA_KEY)):
		return null
	var player_variant = raw.get(PLAYER_KEY)
	if not player_variant is Dictionary:
		return null
	var player: Dictionary = player_variant
	if not _has_valid_fields(player):
		return null

	var data := PlayerData.new()
	data.player_id = str(player["id"])
	data.nickname = str(player["nickname"])
	data.level = int(player["level"])
	data.experience = int(player["experience"])
	data.coins = int(player["coins"])
	data.gems = int(player["gems"])
	data.total_wins = int(player["total_wins"])
	data.win_streak = int(player["win_streak"])
	data.total_matches = int(player["total_matches"])
	data.ranking_points = int(player["ranking_points"])
	data.has_banner = bool(player["has_banner"])
	data.equipped_avatar = str(player["equipped_avatar"])
	data.equipped_frame = str(player["equipped_frame"])
	data.equipped_banner = str(player["equipped_banner"])
	data.updated_at = int(raw.get(UPDATED_AT_KEY, 0))

	if not data.is_valid():
		return null
	return data


static func _is_supported_schema(value) -> bool:
	if not _is_number(value):
		return false
	return int(value) == SCHEMA_VERSION


static func _has_valid_fields(player: Dictionary) -> bool:
	for key in STRING_FIELDS:
		if not player.has(key) or typeof(player[key]) != TYPE_STRING:
			return false
	for key in INT_FIELDS:
		if not player.has(key) or not _is_number(player[key]):
			return false
	if not player.has("has_banner") or typeof(player["has_banner"]) != TYPE_BOOL:
		return false
	return true


static func _is_number(value) -> bool:
	var value_type := typeof(value)
	return value_type == TYPE_INT or value_type == TYPE_FLOAT
