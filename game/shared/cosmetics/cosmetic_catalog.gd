extends RefCounted
class_name CosmeticCatalog

# Catálogo centralizado de cosméticos equipados.
#
# Extrai, a partir das listas de cosméticos vindas do servidor
# (cosmeticsEquipped, em dicionários ou InventoryItem), o assetPath
# equipado de cada categoria. É a única fonte dessa extração: telas,
# mappers e viewmodels não procuram categorias manualmente.
#
# Cada categoria é independente: sem item equipado válido, o caminho
# é "" e quem chama mantém o visual atual (fallback papel da camada
# CosmeticAssets).

const CATEGORY_AVATAR := "AVATAR"
const CATEGORY_BANNER := "BANNER"
const CATEGORY_FRAME := "FRAME"
const CATEGORY_EMOTE := "EMOTE"
const CATEGORY_BOARD := "BOARD"
const CATEGORY_CELL := "CELL"

const CATEGORIES: Array = [
	CATEGORY_AVATAR,
	CATEGORY_BANNER,
	CATEGORY_FRAME,
	CATEGORY_EMOTE,
	CATEGORY_BOARD,
	CATEGORY_CELL,
]

const KIND_EQUIPPABLE := "EQUIPPABLE"


# assetPath equipado da categoria, ou "" quando nada válido equipado.
static func asset_path(cosmetics: Array, category: String) -> String:
	var want := category.strip_edges().to_upper()
	if want.is_empty():
		return ""
	for item_variant in cosmetics:
		if item_variant is InventoryItem:
			var candidate_path := _path_from_inventory_item(item_variant as InventoryItem, want)
			if not candidate_path.is_empty():
				return candidate_path
			continue
		if not item_variant is Dictionary:
			continue
		var candidate := _path_from_dictionary(item_variant as Dictionary, want)
		if not candidate.is_empty():
			return candidate
	return ""


# Mapa categoria -> assetPath ("" quando ausente) para todas as
# categorias conhecidas, incluindo EMOTE (reservado ao futuro).
static func profile_from(cosmetics: Array) -> Dictionary:
	var profile := {}
	for category_variant in CATEGORIES:
		var category := str(category_variant)
		profile[category] = asset_path(cosmetics, category)
	return profile


# Sintetiza um InventoryItem a partir de um assetPath, preservando a
# categoria declarada no próprio caminho ("BANNER/x.webp" -> BANNER).
# O item_id é o próprio caminho, o que permite ligar o sinal
# asset_ready do serviço ao caminho quando o download termina.
static func path_to_item(asset_path: String, category_hint: String = "") -> InventoryItem:
	var clean := asset_path.strip_edges()
	var parsed := EquippableAssetPaths.parse(clean)
	var category := str(parsed.get("category", "")).strip_edges().to_upper()
	if category.is_empty():
		category = category_hint.strip_edges().to_upper()
	return InventoryItem.new(clean, "", KIND_EQUIPPABLE, category, "", 1, true, "", "", clean)


static func _path_from_inventory_item(item: InventoryItem, want_category: String) -> String:
	if item == null:
		return ""
	if item.category.strip_edges().to_upper() != want_category:
		return ""
	if not item.equipped:
		return ""
	return _valid_path(item.asset_path)


static func _path_from_dictionary(item: Dictionary, want_category: String) -> String:
	var category := str(item.get("category", item.get("type", ""))).strip_edges().to_upper()
	if category != want_category:
		return ""
	if item.has("equipped") and not bool(item.get("equipped")):
		return ""
	return _valid_path(str(item.get("assetPath", item.get("asset_path", ""))))


static func _valid_path(raw: String) -> String:
	var clean := raw.strip_edges()
	if clean.is_empty():
		return ""
	if not bool(EquippableAssetPaths.parse(clean).get("valid", false)):
		return ""
	return clean
