extends GutTest

var _shell: Control

func before_each() -> void:
	var p: PackedScene = load("res://features/shell/presentation/views/shell_screen.tscn")
	assert_not_null(p, "ShellScreen deve carregar")
	if p == null:
		return
	_shell = p.instantiate()
	add_child(_shell)
	await get_tree().process_frame
	await get_tree().process_frame

func after_each() -> void:
	if is_instance_valid(_shell):
		_shell.queue_free()
		await get_tree().process_frame

func test_navbar_buttons_nao_sobrepostos_no_topo_esquerdo() -> void:
	assert_not_null(_shell, "Shell instanciada")
	if _shell == null:
		return
	var navbar: Control = _shell.get_node_or_null("Navbar")
	assert_not_null(navbar, "Shell deve ter Navbar")
	if navbar == null:
		return
	# A navbar ancora no rodape da tela: seu topo deve ficar perto do fundo
	var screen_h: float = _shell.get_viewport_rect().size.y
	assert_true(navbar.size.y > 1.0, "Navbar deve ter altura (size=%s)" % str(navbar.size))
	assert_almost_eq(navbar.global_position.y, screen_h - 72.0, 4.0,
		"Navbar deve estar ancorada no rodape (global_y=%s, screen_h=%s)" % [str(navbar.global_position.y), str(screen_h)])

	var row: HBoxContainer = navbar.get_node_or_null("NavMargin/NavRow") as HBoxContainer
	assert_not_null(row, "NavRow existe")
	if row == null:
		return
	var buttons: Array = []
	for child in row.get_children():
		if child is Button:
			buttons.append(child)
	assert_eq(buttons.size(), 5, "Navbar deve ter 5 botoes")
	for i in range(buttons.size()):
		var b: Button = buttons[i]
		assert_true(b.size.x > 1.0 and b.size.y > 1.0,
			"botao %s deve ter tamanho (%s)" % [b.name, str(b.size)])
		for j in range(i + 1, buttons.size()):
			var o: Button = buttons[j]
			assert_false(b.global_position.is_equal_approx(o.global_position),
				"botoes %s e %s nao devem estar sobrepostos (ambos em %s)" % [b.name, o.name, str(b.global_position)])

func test_navbar_tscn_declara_layout_mode_anchors() -> void:
	# Regressao do upgrade p/ Godot 4.8: a reimportacao removeu o
	# `layout_mode = 1` (Anchors) da instancia Navbar na Shell e da raiz
	# BottomNav, fazendo os botoes colapsarem no canto superior esquerdo.
	var shell_tscn := FileAccess.get_file_as_string("res://features/shell/presentation/views/shell_screen.tscn")
	assert_true(shell_tscn.contains("[node name=\"Navbar\"") and shell_tscn.contains("layout_mode = 1\nanchors_preset = 12"),
		"Shell deve declarar a instancia Navbar em modo Anchors no rodape")
	var nav_tscn := FileAccess.get_file_as_string("res://shared/components/navbar/navbar.tscn")
	assert_true(nav_tscn.contains("[node name=\"BottomNav\"") and nav_tscn.contains("layout_mode = 1\nanchors_preset = 12"),
		"Raiz BottomNav deve declarar layout_mode = 1 (Anchors)")
