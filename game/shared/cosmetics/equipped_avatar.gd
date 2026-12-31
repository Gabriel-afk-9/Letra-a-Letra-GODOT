extends RefCounted
class_name EquippedAvatar

# Fachada legado-específica de Avatar sobre a camada centralizada
# (CosmeticCatalog + CosmeticAssets). Mantida para compatibilidade
# com chamadas existentes; categorias novas usam CosmeticCatalog /
# CosmeticAssets diretamente.

const CATEGORY_AVATAR := "AVATAR"
const KIND_EQUIPPABLE := "EQUIPPABLE"


static func avatar_asset_path(cosmetics: Array) -> String:
	return CosmeticCatalog.asset_path(cosmetics, CATEGORY_AVATAR)


static func to_inventory_item(asset_path: String) -> InventoryItem:
	return CosmeticCatalog.path_to_item(asset_path, CATEGORY_AVATAR)


static func fallback_texture() -> Texture2D:
	return CosmeticAssets.default_texture(CATEGORY_AVATAR)


static func texture_for(service: EquippableAssetService, asset_path: String) -> Texture2D:
	return CosmeticAssets.texture_for(service, asset_path, CATEGORY_AVATAR)


static func ensure_downloaded(service: EquippableAssetService, asset_path: String) -> void:
	CosmeticAssets.ensure_downloaded(service, asset_path, CATEGORY_AVATAR)
