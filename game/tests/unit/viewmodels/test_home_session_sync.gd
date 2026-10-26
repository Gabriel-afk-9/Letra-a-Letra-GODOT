extends GutTest

# Tabela da regra de sessão na Home:
#   ONLINE  + sync OK   → ONLINE (atualiza playerdata)
#   ONLINE  + sync falha → ONLINE (arquivo intacto)
#   OFFLINE + sync OK   → ONLINE (promove)
#   OFFLINE + sync falha → OFFLINE (arquivo intacto)
# E: toda entrada na Home dispara a tentativa de sincronização.

const TEST_PATH := "user://gut_home_sync_test.json"


class SuspendingUserRepository:
	extends FakeUserRepository

	func fetch_current_user(access_token: String) -> User:
		fetch_current_user_calls += 1
		await (Engine.get_main_loop() as SceneTree).process_frame
		return scripted_user


var _storage: PlayerDataStorage
var _store: InitialDataStore
var _users: FakeUserRepository
var _vm: HomeViewModel


func before_each() -> void:
	_storage = PlayerDataStorage.new(TEST_PATH)
	_storage.clear()
	_store = InitialDataStore.new()
	_users = FakeUserRepository.new()
	_users.scripted_user = _api_user("Novo", 20)
	_vm = _make_vm(_users)
	SessionStore.end_session()
	SessionStore.set_online(false)


func after_each() -> void:
	_storage.clear()
	SessionStore.end_session()


func _api_user(nickname: String = "Nick", level: int = 10) -> User:
	return User.new("u-1", "jogador@lal.gg", nickname, level, 67, 100, 5, 15, 2, 100, 42)


func _make_vm(user_repository: UserRepository) -> HomeViewModel:
	var usecase := GetCurrentUserUseCase.new(user_repository, SessionStore)
	return HomeViewModel.new(
		usecase,
		NavigationService.new(),
		_store,
		null,
		null,
		null,
		CachePlayerDataUseCase.new(LocalPlayerDataRepository.new(_storage))
	)


func _seed_store(nickname: String = "Antigo", level: int = 1) -> void:
	_store.set_user(_api_user(nickname, level))


func _write_file(nickname: String = "Antigo", level: int = 1) -> void:
	var data := PlayerData.from_user(_api_user(nickname, level))
	assert_true(_storage.save_data(data), "fixture: arquivo válido pré-escrito")


func _start_online() -> void:
	SessionStore.start_session(_api_user(), "access", "refresh")
	SessionStore.set_online(true)


func _start_offline_with_token() -> void:
	# Cenário de sessão restaurada localmente que entrou OFFLINE.
	SessionStore.start_session(_api_user(), "access", "refresh")
	SessionStore.set_online(false)


func test_online_success_stays_online_and_updates_playerdata() -> void:
	_start_online()
	_write_file("Antigo", 1)
	_seed_store("Antigo", 1)

	await _vm.load_initial()

	assert_true(SessionStore.is_online(), "ONLINE + sucesso = ONLINE")
	var cached := _storage.load_data()
	assert_not_null(cached, "sincronização persiste o playerdata")
	assert_eq(cached.nickname, "Novo", "arquivo atualizado com os dados da API")
	assert_eq(_vm.profile().nickname, "Novo", "estado da Home atualizado")


func test_online_failure_stays_online_and_keeps_file() -> void:
	_start_online()
	_write_file("Antigo", 1)
	_seed_store("Antigo", 1)
	_users.scripted_user = null

	await _vm.load_initial()

	assert_true(SessionStore.is_online(), "falha nunca rebaixa ONLINE → OFFLINE")
	assert_eq(_users.fetch_current_user_calls, 1, "a sincronização foi tentada")
	var cached := _storage.load_data()
	assert_not_null(cached)
	assert_eq(cached.nickname, "Antigo", "arquivo válido preservado na falha")
	assert_eq(_vm.profile().nickname, "Antigo", "seed em memória segue na tela")
	assert_false(_vm.has_error(), "falha silenciosa com dado em memória")


func test_offline_success_promotes_to_online() -> void:
	_start_offline_with_token()
	_write_file("Antigo", 1)

	await _vm.load_initial()

	assert_true(SessionStore.is_online(), "OFFLINE + sucesso = ONLINE")
	var cached := _storage.load_data()
	assert_eq(cached.nickname, "Novo", "playerdata atualizado ao promover")


func test_offline_failure_stays_offline() -> void:
	_start_offline_with_token()
	_write_file("Antigo", 1)
	_seed_store("Antigo", 1)
	_users.scripted_user = null

	await _vm.load_initial()

	assert_false(SessionStore.is_online(), "OFFLINE + falha = OFFLINE")
	var cached := _storage.load_data()
	assert_eq(cached.nickname, "Antigo", "falha não sobrescreve os dados locais")
	assert_eq(_vm.profile().nickname, "Antigo", "fallback local exibido")


func test_connection_loss_mid_session_never_downgrades() -> void:
	# Nenhum listener de conectividade: a falha da requisição apenas
	# retorna; o estado permanece o que a entrada definiu.
	_start_online()
	_users.scripted_user = null

	await _vm.load_initial()

	assert_true(SessionStore.is_online(), "perda de conexão não altera o estado")
	assert_true(_vm.has_error(), "sem dado em memória, o erro atual é exibido")


func test_home_entry_always_attempts_api_sync() -> void:
	_start_online()
	_seed_store("Antigo", 1)

	await _vm.load_initial()

	assert_eq(_users.fetch_current_user_calls, 1,
		"mesmo com dado em memória, a entrada tenta sincronizar")


func test_duplicate_entry_does_not_duplicate_request() -> void:
	_start_online()
	_seed_store()
	var suspending := SuspendingUserRepository.new()
	suspending.scripted_user = _api_user("Novo", 20)
	_vm = _make_vm(suspending)

	_vm.load_initial()
	_vm.load_initial()
	await get_tree().process_frame
	await get_tree().process_frame

	assert_eq(suspending.fetch_current_user_calls, 1,
		"chamada duplicada (_ready + enter) não duplica a requisição")


func test_sync_without_token_fails_without_http() -> void:
	# Sem sessão (entrada offline sem token): nada é pedido à API.
	await _vm.load_initial()

	assert_eq(_users.fetch_current_user_calls, 0, "sem token não há requisição")
	assert_true(SessionStore.is_online() == false)
	assert_true(_vm.has_error(), "sem dado algum, mantém o erro atual da tela")
