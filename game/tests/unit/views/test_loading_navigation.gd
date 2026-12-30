extends GutTest


func test_routes_contain_loading() -> void:
	assert_true(AppRoutes.LOADING.contains("loading_screen.tscn"), "AppRoutes deve expor LOADING")


func test_login_redirects_to_loading() -> void:
	var gd := FileAccess.get_file_as_string("res://features/login/presentation/viewmodels/login_viewmodel.gd")
	assert_true(gd.contains("AppRoutes.LOADING"), "login deve navegar para LOADING")
	assert_false(gd.contains("AppRoutes.SHELL"), "login não deve navegar direto para SHELL")


func test_register_redirects_to_loading() -> void:
	var gd := FileAccess.get_file_as_string("res://features/register/presentation/viewmodels/register_viewmodel.gd")
	assert_true(gd.contains("AppRoutes.LOADING"), "register deve navegar para LOADING")


func test_loading_navigates_to_shell_and_login() -> void:
	var gd := FileAccess.get_file_as_string("res://features/loading/presentation/viewmodels/loading_viewmodel.gd")
	assert_true(gd.contains("go_to_shell()"), "loading libera a shell pelo acesso direto no sucesso")
	assert_true(gd.contains("AppRoutes.LOGIN"), "loading deve voltar ao LOGIN em 401")


func test_shell_destination_always_passes_through_loading() -> void:
	var gd := FileAccess.get_file_as_string("res://core/presentation/navigation/navigation_service.gd")
	assert_true(gd.contains("AppRoutes.LOADING"), "go_to(SHELL) desvia para o LOADING")
	assert_true(gd.contains("func go_to_shell"), "shell direta fica restrita ao bypass")


func test_loading_screen_derives_from_main() -> void:
	var tscn := FileAccess.get_file_as_string("res://features/loading/presentation/views/loading_screen.tscn")
	assert_true(tscn.contains("vertical_clean.jpg"), "loading usa o mesmo background da main")
	assert_true(tscn.contains("l-cell.png"), "loading usa as mesmas células da main")
	assert_true(tscn.contains("lal.png"), "loading usa o mesmo logo da main")
	assert_true(tscn.contains("LoadingBar"), "loading tem barra na região dos botões")
	assert_true(tscn.contains("ProgressBar"), "barra é horizontal programática")
	assert_true(tscn.contains("TENTAR NOVAMENTE"), "loading tem retry")
	assert_false(tscn.contains("GoogleBtn"), "loading remove os botões da main")
	assert_false(tscn.contains("LoginPopup"), "loading não tem popups")
	var gd := FileAccess.get_file_as_string("res://features/loading/presentation/views/loading_screen.gd")
	assert_true(gd.contains("_start_logo_animation"), "loading preserva animação do logo")
	assert_true(gd.contains("CELL_FLIGHT_TIME"), "loading preserva animação das células")
	assert_true(gd.contains("LoadingFactory.create"), "loading monta via factory")


func test_home_uses_cached_user_first() -> void:
	var gd := FileAccess.get_file_as_string("res://features/home/presentation/views/home_screen.gd")
	assert_true(gd.contains("load_initial"), "home deve priorizar o usuário pré-carregado")
	var vm := FileAccess.get_file_as_string("res://features/home/presentation/viewmodels/home_viewmodel.gd")
	assert_true(vm.contains("InitialDataStore"), "home viewmodel deve conhecer o InitialDataStore")


func test_loading_animation_survives_instant_cache_navigation() -> void:
	# Cache completo => Loading navega para a Shell no mesmo frame em
	# que a tela nasce. A animacao das celulas (_start_top_animation)
	# nao pode aguardar process_frame via get_tree() de um no que ja
	# saiu da arvore ("Invalid access to property 'process_frame'").
	var gd := FileAccess.get_file_as_string("res://features/loading/presentation/views/loading_screen.gd")
	var idx := gd.find("func _start_top_animation")
	assert_true(idx >= 0, "_start_top_animation existe")
	var snippet := gd.substr(idx, 600)
	assert_false(snippet.contains("await get_tree()"), "animacao nao pode usar get_tree() cru")
	assert_true(snippet.contains("Engine.get_main_loop()"), "animacao deve usar a SceneTree global")
	assert_true(snippet.contains("is_inside_tree()"), "animacao deve abortar fora da arvore")

	var main_gd := FileAccess.get_file_as_string("res://features/main/presentation/views/main_screen.gd")
	var main_idx := main_gd.find("func _start_top_animation")
	assert_true(main_idx >= 0, "_start_top_animation da main existe")
	var main_snippet := main_gd.substr(main_idx, 600)
	assert_false(main_snippet.contains("await get_tree()"), "main nao pode usar get_tree() cru na animacao")
	assert_true(main_snippet.contains("Engine.get_main_loop()"), "main deve usar a SceneTree global")
