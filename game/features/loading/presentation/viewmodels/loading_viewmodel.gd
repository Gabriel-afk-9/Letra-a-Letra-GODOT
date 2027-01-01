extends BaseViewModel
class_name LoadingViewModel

signal progress_changed(value: float)
signal status_changed(text: String)
signal loaded

# Tempo mínimo de exibição da tela de carregamento. Com o cache
# completo (cache-first), o usecase conclui sem nenhum await de rede
# e a navegação de saída aconteceria no mesmo frame em que a
# Loading nasce — ela nunca é desenhada e o jogador fica olhando a
# tela cinza do boot splash (ou a Main congelada) até a Shell abrir.
const MIN_DISPLAY_SECONDS := 0.8

var _usecase: LoadInitialDataUseCase
var _navigation: NavigationService
var _session_store
var _data_store: InitialDataStore
var _persistence: SessionPersistence = null
var _cache_repository: InitialDataCacheRepository = null
var _progress: float = 0.0


func _init(
	usecase: LoadInitialDataUseCase,
	navigation: NavigationService,
	session_store,
	data_store: InitialDataStore,
	persistence: SessionPersistence = null,
	cache_repository: InitialDataCacheRepository = null
) -> void:
	_usecase = usecase
	_navigation = navigation
	_session_store = session_store
	_data_store = data_store
	_persistence = persistence
	_cache_repository = cache_repository


func progress() -> float:
	return _progress


func start() -> void:
	if is_loading():
		return
	_clear_error()
	_set_loading(true)
	_set_progress(0.0)
	_set_status("Carregando dados...")
	var started_at_msec := Time.get_ticks_msec()

	var result: LoadingResult = await _usecase.execute(_on_step)

	if result.success:
		# Completa o tempo mínimo de tela antes de sair (mantendo o
		# loading ativo nesse intervalo), para a Loading aparecer
		# mesmo quando os dados vieram do cache.
		_set_progress(1.0)
		await _wait_min_display(started_at_msec)
		loaded.emit()
		_navigation.go_to_shell()
		_set_loading(false)
		return

	if result.unauthorized:
		await _wait_min_display(started_at_msec)
		_end_session()
		_navigation.go_to(AppRoutes.LOGIN)
		_set_loading(false)
		return

	_set_loading(false)
	_set_error(result.message)


func _wait_min_display(started_at_msec: int) -> void:
	var elapsed_seconds := float(Time.get_ticks_msec() - started_at_msec) / 1000.0
	var remaining := MIN_DISPLAY_SECONDS - elapsed_seconds
	if remaining <= 0.0:
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	await tree.create_timer(remaining).timeout


func retry() -> void:
	await start()


func go_to_login() -> void:
	_end_session()
	_navigation.go_to(AppRoutes.LOGIN)


func _end_session() -> void:
	_session_store.end_session()
	_data_store.clear()
	if _persistence != null:
		_persistence.clear()
	if _cache_repository != null:
		_cache_repository.clear()


func _on_step(completed: int, total: int, group_name: String) -> void:
	_set_progress(float(completed) / float(maxi(total, 1)))
	_set_status("%s pronta." % _group_label(group_name))


func _set_progress(value: float) -> void:
	_progress = clampf(value, 0.0, 1.0)
	progress_changed.emit(_progress)


func _set_status(text: String) -> void:
	status_changed.emit(text)


func _group_label(group_name: String) -> String:
	match group_name:
		LoadInitialDataUseCase.GROUP_PROFILE:
			return "Perfil pronto."
		LoadInitialDataUseCase.GROUP_SHOP:
			return "Loja pronta."
		LoadInitialDataUseCase.GROUP_INVENTORY:
			return "Inventário pronto."
		LoadInitialDataUseCase.GROUP_FRIENDS:
			return "Amigos prontos."
	return "Carregamento concluído."
