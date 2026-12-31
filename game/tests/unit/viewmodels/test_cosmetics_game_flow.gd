extends GutTest

var _fake_repo: FakeGameRepository
var _fake_provider: FakeCurrentUserProvider
var _usecase: GameUseCase


func before_each() -> void:
	_fake_repo = FakeGameRepository.new()
	_fake_provider = FakeCurrentUserProvider.new()
	_fake_provider.set_user("me", "Eu")
	_usecase = GameUseCase.new(_fake_repo, _fake_provider)
	_usecase._opponent_id = "opp"


func _state_full(player_id: String) -> GamePlayerState:
	return GamePlayerState.new(
		player_id, [], [],
		"AVATAR/%s.webp" % player_id,
		"FRAME/%s.webp" % player_id,
		"BANNER/%s.webp" % player_id,
		"CELL/%s.webp" % player_id,
		"BOARD/%s.webp" % player_id,
		"EMOTE/%s.webp" % player_id
	)


func test_state_carries_all_cosmetic_paths_and_dict_roundtrip() -> void:
	var state := _state_full("me")
	assert_eq(state.avatar_asset_path, "AVATAR/me.webp")
	assert_eq(state.frame_asset_path, "FRAME/me.webp")
	assert_eq(state.banner_asset_path, "BANNER/me.webp")
	assert_eq(state.cell_asset_path, "CELL/me.webp")
	assert_eq(state.board_asset_path, "BOARD/me.webp")
	assert_eq(state.emote_asset_path, "EMOTE/me.webp")
	var dict := state.to_dictionary()
	assert_eq(dict["frame_asset_path"], "FRAME/me.webp")
	assert_eq(dict["cell_asset_path"], "CELL/me.webp")
	var legacy := GamePlayerState.new("opp", [], [], "AVATAR/opp.webp")
	assert_eq(legacy.frame_asset_path, "")
	assert_eq(legacy.cell_asset_path, "")


func test_matchmaking_player_carries_all_paths() -> void:
	var player := MatchmakingPlayer.new("p1", "Nick", "AVATAR/a.webp", "FRAME/f.webp", "BANNER/b.webp", "CELL/c.webp", "BOARD/d.webp", "EMOTE/e.webp")
	assert_eq(player.frame_asset_path, "FRAME/f.webp")
	assert_eq(player.cell_asset_path, "CELL/c.webp")
	var dict := player.to_dictionary()
	assert_eq(dict["frame_asset_path"], "FRAME/f.webp")
	assert_eq(dict["board_asset_path"], "BOARD/d.webp")
	var legacy := MatchmakingPlayer.new("p2", "Nick2", "AVATAR/x.webp")
	assert_eq(legacy.banner_asset_path, "")


func test_usecase_emits_new_cosmetics_once_deduped() -> void:
	watch_signals(_usecase)
	_usecase._on_players_updated([_state_full("me"), _state_full("opp")])
	assert_signal_emitted_with_parameters(_usecase, "my_frame_updated", ["FRAME/me.webp"])
	assert_signal_emitted_with_parameters(_usecase, "opponent_frame_updated", ["FRAME/opp.webp"])
	assert_signal_emitted_with_parameters(_usecase, "my_banner_updated", ["BANNER/me.webp"])
	assert_signal_emitted_with_parameters(_usecase, "opponent_banner_updated", ["BANNER/opp.webp"])
	assert_signal_emitted_with_parameters(_usecase, "my_cell_updated", ["CELL/me.webp"])
	assert_signal_emitted_with_parameters(_usecase, "opponent_cell_updated", ["CELL/opp.webp"])
	assert_signal_emitted_with_parameters(_usecase, "my_board_updated", ["BOARD/me.webp"])
	assert_signal_emitted_with_parameters(_usecase, "opponent_board_updated", ["BOARD/opp.webp"])
	var before_frame: int = get_signal_emit_count(_usecase, "my_frame_updated")
	_usecase._on_players_updated([_state_full("me"), _state_full("opp")])
	assert_eq(get_signal_emit_count(_usecase, "my_frame_updated"), before_frame, "mesmo path não reemite")


func test_start_with_cosmetics_starts_repository_once() -> void:
	var my_profile := {
		"AVATAR": "AVATAR/me.webp", "FRAME": "FRAME/me.webp",
		"BANNER": "BANNER/me.webp", "CELL": "CELL/me.webp", "BOARD": "BOARD/me.webp",
	}
	var opp_profile := {
		"AVATAR": "AVATAR/opp.webp", "FRAME": "FRAME/opp.webp",
		"BANNER": "BANNER/opp.webp", "CELL": "CELL/opp.webp", "BOARD": "BOARD/opp.webp",
	}
	_usecase.start_with_cosmetics("g1", "opp", my_profile, opp_profile)
	assert_eq(_fake_repo.start_game_id, "g1", "repository.start deve ter rodado com o game id")
	assert_eq(_usecase._my_avatar_path, "AVATAR/me.webp")
	assert_eq(_usecase._my_frame_path, "FRAME/me.webp")
	assert_eq(_usecase._my_cell_path, "CELL/me.webp")
	assert_eq(_usecase._opponent_board_path, "BOARD/opp.webp")


func test_viewmodel_texture_for_cosmetic_fallbacks() -> void:
	var vm := GameViewModel.new(_usecase, null)
	assert_null(vm.texture_for_cosmetic("", "FRAME"))
	assert_null(vm.texture_for_cosmetic("FRAME/inexistente.webp", "FRAME"))
	assert_null(vm.texture_for_cosmetic("BOARD/inexistente.webp", "BOARD"))
	assert_not_null(vm.texture_for_cosmetic("CELL/inexistente.webp", "CELL"), "célula sem asset local usa o default empacotado")
	assert_not_null(vm.texture_for_cosmetic("AVATAR/inexistente.webp", "AVATAR"), "avatar sem asset local usa o default")
