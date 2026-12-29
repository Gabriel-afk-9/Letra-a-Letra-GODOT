extends GutTest


class FakePlayerDataRepository:
	extends PlayerDataRepository
	var saved: Array = []
	var save_result := true

	func save(player_data: PlayerData) -> bool:
		if save_result:
			saved.append(player_data)
		return save_result


var _repo: FakePlayerDataRepository
var _store: InitialDataStore
var _users: FakeUserRepository
var _vm: HomeViewModel


func before_each() -> void:
	_repo = FakePlayerDataRepository.new()
	_store = InitialDataStore.new()
	_users = FakeUserRepository.new()
	_users.scripted_user = _api_user()
	_vm = _make_vm(_repo)
	SessionStore.end_session()


func after_each() -> void:
	# Garante que o token de teste não vaze para outros testes da suíte.
	SessionStore.end_session()


func _make_vm(repo: PlayerDataRepository) -> HomeViewModel:
	var usecase := GetCurrentUserUseCase.new(_users, SessionStore)
	return HomeViewModel.new(
		usecase,
		NavigationService.new(),
		_store,
		null,
		null,
		null,
		CachePlayerDataUseCase.new(repo)
	)


func _api_user() -> User:
	return User.new("u-1", "jogador@lal.gg", "Nick", 10, 67, 100, 5, 15, 2, 100, 42)


func test_load_initial_success_persists_player_data() -> void:
	SessionStore.start_session(_api_user(), "access")
	_store.set_user(_api_user())

	await _vm.load_initial()

	assert_eq(_repo.saved.size(), 1, "deve persistir após a sincronização")
	var data: PlayerData = _repo.saved[0]
	assert_eq(data.player_id, "u-1")
	assert_eq(data.nickname, "Nick")
	assert_eq(data.level, 10)
	assert_eq(data.coins, 100)
	assert_gt(data.updated_at, 0, "deve registrar o horário da persistência")
	assert_not_null(_vm.profile(), "estado da Home aplicado normalmente")


func test_load_user_from_api_persists_player_data() -> void:
	SessionStore.set_tokens("token-de-teste")

	await _vm.load_user()

	assert_eq(_repo.saved.size(), 1, "deve persistir após o fetch da API")
	assert_eq(_repo.saved[0].player_id, "u-1")
	assert_not_null(_vm.profile())


func test_failed_persistence_does_not_break_home_flow() -> void:
	SessionStore.start_session(_api_user(), "access")
	_repo.save_result = false
	var profile_events: Array = []
	_vm.profile_changed.connect(func(profile): profile_events.append(profile))

	await _vm.load_initial()

	assert_eq(_repo.saved.size(), 0, "falha de gravação não registra dados")
	assert_not_null(_vm.profile(), "Home continua funcionando")
	assert_eq(profile_events.size(), 1, "sinal emitido normalmente")


func test_home_without_cache_usecase_still_works() -> void:
	_store.set_user(_api_user())
	_users.scripted_user = null
	var usecase := GetCurrentUserUseCase.new(_users, SessionStore)
	var vm := HomeViewModel.new(usecase, NavigationService.new(), _store)

	await vm.load_initial()

	assert_not_null(vm.profile(), "usecase opcional ausente não quebra a Home")
	assert_true(vm.profile().nickname == "Nick", "seed em memória exibido")


func test_cache_is_not_persisted_when_api_fails() -> void:
	_users.scripted_user = null
	SessionStore.set_tokens("token-de-teste")

	await _vm.load_user()

	assert_eq(_repo.saved.size(), 0, "não persiste dados quando a API falha")
	assert_null(_vm.profile())
