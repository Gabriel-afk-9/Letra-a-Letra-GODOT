extends GutTest

func test_found_shows_disabled_instead_of_hidden() -> void:
	var text := FileAccess.get_file_as_string("res://features/matchmaking/presentation/views/matchmaking_screen.gd")
	assert_true(text.contains("MatchmakingState.FOUND"))
	var found_idx := text.find("FOUND:")
	var snippet := text.substr(found_idx, 300)
	assert_true(snippet.contains("cancel_button.show()"), "FOUND should show")
	assert_true(snippet.contains("cancel_button.disabled = true"), "FOUND should be disabled")
	assert_false(snippet.contains("hide()"), "FOUND should not hide")

func test_connecting_shows_disabled() -> void:
	var text := FileAccess.get_file_as_string("res://features/matchmaking/presentation/views/matchmaking_screen.gd")
	var idx := text.find("CONNECTING:")
	var snippet := text.substr(idx, 300)
	assert_true(snippet.contains("cancel_button.show()"))
	assert_true(snippet.contains("cancel_button.disabled = true"))

func test_cancel_uses_disabled_style() -> void:
	var tscn := FileAccess.get_file_as_string("res://features/matchmaking/presentation/views/matchmaking_screen.tscn")
	assert_true(tscn.contains("disabled_button.tres"), "CancelButton should reference disabled_button.tres")
	assert_true(tscn.contains("theme_override_styles/disabled"))

func test_matchmaking_cards_do_not_show_player_stats() -> void:
	var screen := FileAccess.get_file_as_string("res://features/matchmaking/presentation/views/matchmaking_screen.gd")
	assert_false(screen.contains("set_stats_from_player"), "cards da espera não alimentam stats")
	assert_false(screen.contains("current_player_stats"), "espera não busca stats do jogador local")

	var usecase := FileAccess.get_file_as_string("res://features/matchmaking/application/usecases/matchmaking_usecase.gd")
	assert_false(usecase.contains("current_player_matchmaking_player"), "usecase não monta stats para a espera")

	var player := FileAccess.get_file_as_string("res://features/matchmaking/domain/models/matchmaking_player.gd")
	assert_false(player.contains("wins"), "MatchmakingPlayer não carrega vitórias")
	assert_false(player.contains("streak"), "MatchmakingPlayer não carrega streak")
	assert_false(player.contains("matches"), "MatchmakingPlayer não carrega partidas")

	var home := FileAccess.get_file_as_string("res://features/home/presentation/views/home_screen.gd")
	assert_true(home.contains("set_stats_from_profile"), "stats continuam só na tela inicial")
