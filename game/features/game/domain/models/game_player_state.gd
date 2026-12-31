extends RefCounted
class_name GamePlayerState


const INVENTORY_SIZE := 5


var player_id: String
var inventory: Array[GamePower]
var effects: Array = []
var avatar_asset_path: String = ""
var frame_asset_path: String = ""
var banner_asset_path: String = ""
var cell_asset_path: String = ""
var board_asset_path: String = ""
var emote_asset_path: String = ""


func _init(
	p_player_id: String,
	p_inventory: Array[GamePower] = [],
	p_effects: Array = [],
	p_avatar_asset_path: String = "",
	p_frame_asset_path: String = "",
	p_banner_asset_path: String = "",
	p_cell_asset_path: String = "",
	p_board_asset_path: String = "",
	p_emote_asset_path: String = ""
) -> void:
	player_id = p_player_id
	inventory = p_inventory
	effects = p_effects
	avatar_asset_path = p_avatar_asset_path
	frame_asset_path = p_frame_asset_path
	banner_asset_path = p_banner_asset_path
	cell_asset_path = p_cell_asset_path
	board_asset_path = p_board_asset_path
	emote_asset_path = p_emote_asset_path


func to_dictionary() -> Dictionary:
	var parsed_inventory: Array = []

	for slot in inventory:
		if slot is GamePower:
			parsed_inventory.append(slot.to_dictionary())
		else:
			parsed_inventory.append(null)

	return {
		"id": player_id,
		"inventory": parsed_inventory,
		"effects": effects.duplicate(),
		"avatar_asset_path": avatar_asset_path,
		"frame_asset_path": frame_asset_path,
		"banner_asset_path": banner_asset_path,
		"cell_asset_path": cell_asset_path,
		"board_asset_path": board_asset_path,
		"emote_asset_path": emote_asset_path
	}


static func from_dictionary(data: Dictionary) -> GamePlayerState:
	return GamePlayerStateMapper.to_domain(data)
