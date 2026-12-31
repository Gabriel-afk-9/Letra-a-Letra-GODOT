extends GutTest

var _staged: Array = []


func after_each() -> void:
	for path in _staged:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	StagedCosmetics.clear(_staged)


func _cosmetics() -> Array:
	return [
		{"itemId": "1", "name": "Ceo", "category": "AVATAR", "equipped": true, "assetPath": "AVATAR/ceo.webp"},
		{"itemId": "2", "name": "Verde", "category": "BANNER", "equipped": true, "assetPath": "BANNER/green.webp"},
		{"itemId": "3", "name": "Ouro", "category": "FRAME", "equipped": true, "assetPath": "FRAME/gold.webp"},
		{"itemId": "4", "name": "Vitoria", "category": "EMOTE", "equipped": true, "assetPath": "EMOTE/victory.webp"},
		{"itemId": "5", "name": "Tab", "category": "BOARD", "equipped": true, "assetPath": "BOARD/neon.webp"},
		{"itemId": "6", "name": "Cel", "category": "CELL", "equipped": true, "assetPath": "CELL/blue.webp"},
		{"itemId": "7", "name": "Outro", "category": "AVATAR", "equipped": false, "assetPath": "AVATAR/outro.webp"},
	]


func test_profile_from_extracts_all_six_categories() -> void:
	var profile := CosmeticCatalog.profile_from(_cosmetics())
	assert_eq(profile["AVATAR"], "AVATAR/ceo.webp")
	assert_eq(profile["BANNER"], "BANNER/green.webp")
	assert_eq(profile["FRAME"], "FRAME/gold.webp")
	assert_eq(profile["EMOTE"], "EMOTE/victory.webp")
	assert_eq(profile["BOARD"], "BOARD/neon.webp")
	assert_eq(profile["CELL"], "CELL/blue.webp")


func test_no_cosmetics_profile_is_empty() -> void:
	var profile := CosmeticCatalog.profile_from([])
	assert_eq(profile.size(), 6)
	for category in CosmeticCatalog.CATEGORIES:
		assert_eq(profile[category], "", "sem equipado %s deve ser vazio" % category)


func test_asset_path_ignores_unequipped_and_invalid() -> void:
	assert_eq(CosmeticCatalog.asset_path(_cosmetics(), "FRAME"), "FRAME/gold.webp")
	var only_unequipped := [{"category": "AVATAR", "equipped": false, "assetPath": "AVATAR/x.webp"}]
	assert_eq(CosmeticCatalog.asset_path(only_unequipped, "AVATAR"), "")
	assert_eq(CosmeticCatalog.asset_path([{"category": "AVATAR", "equipped": true, "assetPath": "../x.webp"}], "AVATAR"), "")
	assert_eq(CosmeticCatalog.asset_path([], "CELL"), "")


func test_asset_path_supports_inventory_items_and_legacy_type_key() -> void:
	var item := InventoryItem.from_dictionary({
		"itemId": "c-1", "name": "Cel", "kind": "EQUIPPABLE",
		"category": "CELL", "equipped": true, "assetPath": "CELL/blue.webp",
	})
	assert_eq(CosmeticCatalog.asset_path([item], "CELL"), "CELL/blue.webp")
	var legacy := [{"name": "Y", "type": "BOARD", "equipped": true, "assetPath": "BOARD/neon.webp"}]
	assert_eq(CosmeticCatalog.asset_path(legacy, "board"), "BOARD/neon.webp")


func test_path_to_item_preserves_category_and_item_id_is_path() -> void:
	var item := CosmeticCatalog.path_to_item("BANNER/green.webp")
	assert_eq(item.category, "BANNER")
	assert_eq(item.item_id, "BANNER/green.webp")
	assert_eq(item.asset_path, "BANNER/green.webp")
	assert_true(item.equipped)
	var hinted := CosmeticCatalog.path_to_item("  CELL/blue.webp  ", "CELL")
	assert_eq(hinted.category, "CELL")
	assert_eq(hinted.asset_path, "CELL/blue.webp")


func test_emote_is_reserved_not_static() -> void:
	assert_false(CosmeticAssets.is_static_category("EMOTE"), "EMOTE é animação futura, não textura estática")
	assert_true(CosmeticAssets.is_static_category("AVATAR"))
	assert_true(CosmeticAssets.is_static_category("BANNER"))
	assert_true(CosmeticAssets.is_static_category("FRAME"))
	assert_true(CosmeticAssets.is_static_category("BOARD"))
	assert_true(CosmeticAssets.is_static_category("CELL"))
	assert_eq(CosmeticCatalog.asset_path(_cosmetics(), "EMOTE"), "EMOTE/victory.webp")


func test_equipped_texture_fallbacks_per_category() -> void:
	assert_null(CosmeticAssets.equipped_texture(null, [], "FRAME"))
	assert_not_null(CosmeticAssets.equipped_texture(null, [], "CELL"), "célula sem equipado usa o default empacotado")
	assert_null(CosmeticAssets.equipped_texture(null, [], "BOARD"))
	assert_null(CosmeticAssets.equipped_texture(null, [], "BANNER"))
	assert_not_null(CosmeticAssets.equipped_texture(null, [], "AVATAR"), "avatar sem equipado mantém default atual")
	assert_null(CosmeticAssets.texture_if_present("FRAME/inexistente.webp"))
	assert_null(CosmeticAssets.texture_if_present(""))


func test_bundled_defaults_are_real_webp_assets() -> void:
	for category in ["AVATAR", "CELL"]:
		var path := EquippableAssetPaths.default_res_path(category)
		assert_true(ResourceLoader.exists(path), "default empacotado existe: %s" % path)
		var tex := CosmeticAssets.default_texture(category)
		assert_not_null(tex, "default carrega textura: %s" % category)
		if tex != null:
			assert_true(tex.get_width() > 0 and tex.get_height() > 0, "default tem tamanho válido: %s" % category)
	assert_eq(EquippableAssetPaths.default_res_path("BANNER"), "", "banner sem default empacotado")
	assert_eq(EquippableAssetPaths.default_res_path("FRAME"), "", "frame sem default empacotado")
	assert_eq(EquippableAssetPaths.default_res_path("EMOTE"), "", "emote sem default empacotado")


func test_bundled_extra_avatar_assets_are_loadable() -> void:
	for extra in ["AVATAR/default.webp", "AVATAR/evil.webp", "AVATAR/pie.webp"]:
		assert_true(CosmeticAssets.has_local(extra), "extra empacotado presente: %s" % extra)
		var tex := CosmeticAssets.texture_if_present(extra)
		assert_not_null(tex, "extra empacotado carrega: %s" % extra)
		if tex != null:
			assert_true(tex.get_width() > 0 and tex.get_height() > 0, "extra tem tamanho válido: %s" % extra)


func test_texture_for_missing_asset_returns_default_or_null() -> void:
	assert_null(CosmeticAssets.texture_for(null, "FRAME/inexistente.webp", "FRAME"))
	assert_eq(CosmeticAssets.texture_for(null, "", "AVATAR"), CosmeticAssets.default_texture("AVATAR"))


func test_staged_local_texture_loads_and_cleans_up() -> void:
	var tex: Texture2D = StagedCosmetics.stage_png(_staged, "CELL/teste_celula.webp", Color.GREEN)
	assert_not_null(tex)
	assert_true(CosmeticAssets.has_local("CELL/teste_celula.webp"))
	assert_not_null(CosmeticAssets.texture_if_present("CELL/teste_celula.webp"))
	assert_false(CosmeticAssets.needs_download(null, "CELL/teste_celula.webp"))


func test_needs_download_when_missing_but_service_present() -> void:
	var service := EquippableAssetService.new()
	add_child(service)
	assert_true(CosmeticAssets.needs_download(service, "CELL/inexistente.webp", "CELL"))
	assert_false(CosmeticAssets.needs_download(service, ""))
	assert_false(CosmeticAssets.is_downloading(service, "CELL/inexistente.webp"))
	service.queue_free()
