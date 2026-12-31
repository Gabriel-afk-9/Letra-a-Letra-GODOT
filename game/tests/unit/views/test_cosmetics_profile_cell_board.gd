extends GutTest

var _staged: Array = []


func after_each() -> void:
	StagedCosmetics.clear(_staged)


func _flat_color_texture(color: Color) -> Texture2D:
	var image := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	image.fill(color)
	return ImageTexture.create_from_image(image)


func _make_profile() -> PlayerProfile:
	var scene: PackedScene = load("res://assets/components/player_profile/player_profile.tscn")
	var profile := scene.instantiate() as PlayerProfile
	add_child(profile)
	return profile


func test_profile_no_cosmetics_hides_all_layers() -> void:
	var profile := _make_profile()
	profile.apply_profile(null, null, null)
	assert_null(profile.avatar_rect.texture)
	assert_false(profile.frame_rect.visible, "sem moldura equipada a camada some")
	assert_false(profile.banner_rect.visible, "sem banner equipado a camada some")
	assert_eq(profile.banner_rect.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_eq(profile.frame_rect.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_eq(profile.avatar_rect.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	profile.queue_free()


func test_profile_avatar_frame_banner_composition() -> void:
	var profile := _make_profile()
	var avatar := _flat_color_texture(Color.BLUE)
	var frame := _flat_color_texture(Color.GOLD)
	var banner := _flat_color_texture(Color.RED)
	profile.apply_profile(avatar, frame, banner)
	assert_eq(profile.avatar_rect.texture, avatar)
	assert_eq(profile.frame_rect.texture, frame)
	assert_true(profile.frame_rect.visible)
	assert_eq(profile.banner_rect.texture, banner)
	assert_true(profile.banner_rect.visible)
	assert_eq(profile.avatar_rect.stretch_mode, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	assert_eq(profile.frame_rect.stretch_mode, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	assert_eq(profile.banner_rect.stretch_mode, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	profile.queue_free()


func test_profile_avatar_only() -> void:
	var profile := _make_profile()
	var avatar := _flat_color_texture(Color.BLUE)
	profile.apply_profile(avatar, null, null)
	assert_eq(profile.avatar_rect.texture, avatar)
	assert_false(profile.frame_rect.visible)
	assert_false(profile.banner_rect.visible)
	profile.queue_free()


func test_profile_same_component_all_contexts_sizes() -> void:
	for size in [Vector2(70, 70), Vector2(64, 64), Vector2(56, 56), Vector2(60, 60)]:
		var profile := _make_profile()
		profile.set_avatar_minimum_size(size)
		assert_eq(profile.custom_minimum_size, size)
		assert_eq(profile.avatar_rect.custom_minimum_size, size)
		profile.queue_free()


func test_profile_frame_box_fills_component_not_top_left() -> void:
	var profile := _make_profile()
	profile.set_avatar_minimum_size(Vector2(70, 70))
	profile.size = Vector2(70, 70)
	await get_tree().process_frame
	var box := profile.frame_box
	assert_eq(box.anchor_right, 1.0, "FrameBox ancora na direita do componente")
	assert_eq(box.anchor_bottom, 1.0, "FrameBox ancora embaixo do componente")
	assert_almost_eq(box.size.x, 70.0, 1.0, "FrameBox preenche a largura do componente")
	assert_almost_eq(box.size.y, 70.0, 1.0, "FrameBox preenche a altura do componente")
	assert_almost_eq(box.global_position.x, profile.global_position.x, 1.0, "FrameBox não cola no canto por offset próprio")
	profile.queue_free()


func test_profile_frame_texture_has_rounded_mask() -> void:
	var profile := _make_profile()
	assert_not_null(profile.frame_rect.material, "moldura usa máscara arredondada")
	assert_true(profile.frame_rect.material is ShaderMaterial)
	profile.queue_free()


func _assert_avatar_geometry(card: PlayerCard, expected: Vector2) -> void:
	assert_not_null(card.avatar, "card tem avatar")
	var profile := card.avatar_frame
	var box := card.get_node_or_null("MarginContainer/CardVBox/TopRow/AvatarFrame/FrameBox") as Control
	assert_not_null(box, "FrameBox existe")
	assert_almost_eq(card.avatar.size.x, expected.x, 1.5, "avatar largura")
	assert_almost_eq(card.avatar.size.y, expected.y, 1.5, "avatar altura")
	assert_almost_eq(card.avatar.global_position.x, profile.global_position.x, 1.5, "avatar alinhado à esquerda do profile")
	assert_almost_eq(card.avatar.global_position.y, profile.global_position.y, 1.5, "avatar alinhado ao topo do profile")
	assert_almost_eq(box.size.x, expected.x, 1.5, "FrameBox não vaza do profile")
	assert_almost_eq(box.global_position.x, profile.global_position.x, 1.5, "FrameBox alinhado ao profile")


func test_player_card_avatar_geometry_compact_and_normal() -> void:
	var scene: PackedScene = load("res://assets/components/game/player/player_info_bar.tscn")
	var bar: Control = scene.instantiate()
	add_child(bar)
	bar.size = Vector2(400, 140)
	await get_tree().process_frame
	await get_tree().process_frame
	var card: PlayerCard = bar.get_node("CardsRow/MyCardWrapper/MyPlayerCard") as PlayerCard
	assert_not_null(card, "card da partida existe")
	card.set_compact(true)
	await get_tree().process_frame
	await get_tree().process_frame
	_assert_avatar_geometry(card, Vector2(60, 60))
	card.set_compact(false)
	await get_tree().process_frame
	await get_tree().process_frame
	_assert_avatar_geometry(card, Vector2(70, 70))
	bar.queue_free()


func test_cell_background_does_not_break_states_or_clear() -> void:
	var scene: PackedScene = load("res://assets/components/game/board/cell_view.tscn")
	var cv: CellView = scene.instantiate()
	add_child(cv)
	await get_tree().process_frame
	var bg_tex := _flat_color_texture(Color.GREEN)
	cv.set_cosmetic_background(bg_tex)
	var bg := cv.get_node("CosmeticBackground") as TextureRect
	assert_true(bg.visible)
	assert_true(bg.show_behind_parent, "fundo cosmético desenha atrás do botão (letra/cor por cima)")
	assert_not_null(bg.material, "fundo cosmético recorta os cantos arredondados")
	assert_eq(bg.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_eq(cv.get_child(0), bg, "cosmetic é a primeira camada (atrás de tudo)")
	cv.apply_state("HIDDEN", "", [], 30.0)
	assert_true(bg.visible, "apply_state não deve limpar o fundo cosmético")
	assert_eq(bg.texture, bg_tex)
	cv.apply_state("REVEALED_ME", "A", [], 30.0)
	assert_eq(cv.text, "A", "letra continua por cima do fundo")
	assert_eq(cv.get_theme_color("font_color"), Color(0.15, 0.15, 0.15, 1))
	assert_true(cv.get_node("InnerBorder").visible)
	cv.apply_state("CLAIMED_ME", "C", [], 30.0)
	assert_eq((cv.get_theme_stylebox("normal") as StyleBoxFlat).bg_color, Color(0.101960786, 0.57254905, 0.9019608, 1))
	assert_eq(cv.text, "C")
	cv.set_cosmetic_background(null)
	assert_false(bg.visible, "nulo volta ao visual atual")
	assert_null(bg.texture)
	cv.queue_free()


func test_board_backgrounds_are_independent_layers() -> void:
	var scene: PackedScene = load("res://assets/components/game/board/board_view.tscn")
	var board: BoardView = scene.instantiate()
	add_child(board)
	await get_tree().process_frame
	var grid: GridContainer = board.get_node("BoardGrid") as GridContainer
	assert_not_null(grid)
	assert_eq(grid.columns, 10)
	var cell_bg := board.get_node("BoardCosmeticBackground") as TextureRect
	assert_not_null(cell_bg)
	assert_true(cell_bg.show_behind_parent, "fundo do tabuleiro desenha atrás do painel")
	assert_false(cell_bg.visible, "tabuleiro começa sem fundo cosmético visível")
	assert_null(cell_bg.texture)
	var board_bg := _flat_color_texture(Color.PURPLE)
	board.set_cosmetic_background(board_bg)
	var bg_rect := board.get_node("BoardCosmeticBackground") as TextureRect
	assert_true(bg_rect.visible)
	assert_eq(bg_rect.texture, board_bg)
	assert_eq(bg_rect.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_eq(board.get_child(0), bg_rect, "fundo do tabuleiro fica atrás da grade")
	var cell_tex := _flat_color_texture(Color.GREEN)
	board.set_cell_cosmetic_background(cell_tex)
	var any_cell: CellView = board.get_cell(Vector2i(0, 0))
	assert_not_null(any_cell)
	assert_eq(any_cell.get_cosmetic_background(), cell_tex, "CELL sem BOARD aplica nas células")
	board.set_cosmetic_background(null)
	assert_false(bg_rect.visible, "sem BOARD volta ao painel atual")
	assert_eq(any_cell.get_cosmetic_background(), cell_tex, "CELL continua independente do BOARD")
	board.set_cell_cosmetic_background(null)
	assert_null(any_cell.get_cosmetic_background(), "sem CELL volta ao botão atual")
	board.queue_free()


func test_cell_and_board_together() -> void:
	var scene: PackedScene = load("res://assets/components/game/board/board_view.tscn")
	var board: BoardView = scene.instantiate()
	add_child(board)
	await get_tree().process_frame
	var board_tex := _flat_color_texture(Color.PURPLE)
	var cell_tex := _flat_color_texture(Color.GREEN)
	board.set_cosmetic_background(board_tex)
	board.set_cell_cosmetic_background(cell_tex)
	assert_eq(board.get_cosmetic_background(), board_tex)
	var cell: CellView = board.get_cell(Vector2i(3, 4))
	assert_not_null(cell)
	assert_eq(cell.get_cosmetic_background(), cell_tex)
	cell.apply_state("REVEALED_OPPONENT", "B", [], 30.0)
	assert_eq(cell.text, "B", "letra/efeitos seguem sobre os dois fundos")
	assert_eq(cell.get_cosmetic_background(), cell_tex)
	board.queue_free()
