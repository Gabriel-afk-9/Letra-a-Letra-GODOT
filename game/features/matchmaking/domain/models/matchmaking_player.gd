extends RefCounted
class_name MatchmakingPlayer


var id: String
var nickname: String
var avatar_asset_path: String
var frame_asset_path: String
var banner_asset_path: String
var cell_asset_path: String
var board_asset_path: String
var emote_asset_path: String


func _init(
	p_id: String,
	p_nickname: String,
	p_avatar_asset_path: String = "",
	p_frame_asset_path: String = "",
	p_banner_asset_path: String = "",
	p_cell_asset_path: String = "",
	p_board_asset_path: String = "",
	p_emote_asset_path: String = ""
) -> void:
	id = p_id
	nickname = p_nickname
	avatar_asset_path = p_avatar_asset_path
	frame_asset_path = p_frame_asset_path
	banner_asset_path = p_banner_asset_path
	cell_asset_path = p_cell_asset_path
	board_asset_path = p_board_asset_path
	emote_asset_path = p_emote_asset_path


func to_dictionary() -> Dictionary:
	return {
		"id": id,
		"nickname": nickname,
		"avatar_asset_path": avatar_asset_path,
		"frame_asset_path": frame_asset_path,
		"banner_asset_path": banner_asset_path,
		"cell_asset_path": cell_asset_path,
		"board_asset_path": board_asset_path,
		"emote_asset_path": emote_asset_path
	}

static func from_dictionary(
	data: Dictionary
) -> MatchmakingPlayer:
	return MatchmakingPlayerMapper.to_domain(data)
