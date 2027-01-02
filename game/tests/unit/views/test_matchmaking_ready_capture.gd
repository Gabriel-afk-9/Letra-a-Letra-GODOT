extends GutTest

# Regressão: _prepare_game_scene fazia add_child(game) na raiz (já dentro
# da árvore) e só depois `await game.ready`. Como o add_child dispara o
# _ready de forma síncrona, o sinal já tinha sido emitido e o await nunca
# retornava — o READY nunca era enviado e a API expirava a preparação.
func test_ready_is_captured_before_add_child() -> void:
	var text := FileAccess.get_file_as_string("res://features/matchmaking/presentation/views/matchmaking_screen.gd")
	assert_true(text.contains("is_node_ready()"), "deve checar is_node_ready antes de aguardar")
	assert_true(text.contains("game.ready.connect"), "deve conectar ready antes do add_child")
	var connect_idx := text.find("game.ready.connect")
	var add_idx := text.find("get_tree().root.add_child(game)")
	assert_true(connect_idx >= 0 and add_idx >= 0 and connect_idx < add_idx, "connect do ready deve vir antes do add_child")
	assert_false(text.contains("await game.ready"), "await game.ready pós-add_child trava para sempre")

func test_board_ready_is_captured_before_await() -> void:
	var text := FileAccess.get_file_as_string("res://features/game/presentation/views/game_screen.gd")
	assert_true(text.contains("board_view.is_node_ready()"), "deve checar is_node_ready do BoardView")
	assert_true(text.contains("board_view.ready.connect"), "deve conectar ready do BoardView antes de aguardar")
	assert_false(text.contains("await board_view.ready"), "await board_view.ready pós-ready trava para sempre")

# Regressão 2 (confirmada no aparelho): present_prebuilt desparenta a
# cena da raiz (remove_child), o que dispara o _exit_tree da GameScreen.
# Antes do START ser processado pelo repositório do jogo, esse _exit_tree
# cancelava a preparação e limpava o gameId — o START em trânsito era
# então ignorado ("sem partida em preparação") e o overlay de preparação
# nunca saía da tela.
func test_exit_tree_is_suppressed_while_presenting_prebuilt() -> void:
	var text := FileAccess.get_file_as_string("res://features/game/presentation/views/game_screen.gd")
	assert_true(text.contains("func mark_presenting_prebuilt()"), "GameScreen deve marcar a apresentação")
	assert_true(text.contains("if _presenting_prebuilt:"), "_exit_tree deve ignorar a troca temporária")
	var nav := FileAccess.get_file_as_string("res://core/presentation/navigation/navigation_service.gd")
	assert_true(nav.contains("mark_presenting_prebuilt"), "NavigationService deve marcar antes de remove_child")

# Prova viva do mecanismo: nó adicionado à raiz já dentro da árvore roda
# _ready sincronamente; connect antes do add_child captura o sinal,
# await depois nunca retorna.
func test_ready_after_add_child_never_fires_but_connect_before_does() -> void:
	var script := GDScript.new()
	script.source_code = "extends Node\n\nvar ready_ran := false\n\nfunc _ready() -> void:\n\tready_ran = true\n"
	script.reload()
	var node: Node = script.new()
	var captured := [false]
	node.ready.connect(func() -> void: captured[0] = true)
	add_child(node)
	await get_tree().process_frame
	assert_true(node.ready_ran, "_ready do filho deve rodar no add_child")
	assert_true(captured[0], "connect antes do add_child captura o ready")
	node.queue_free()
	await get_tree().process_frame
