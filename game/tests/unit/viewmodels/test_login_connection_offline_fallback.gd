extends GutTest

# Fallback OFFLINE no login: somente falha de conexão com playerData
# local disponível entra na Home OFFLINE. Credenciais rejeitadas
# permanecem na tela de login com erro.

const TEST_PATH := "user://gut_login_offline_test.json"


class FakeNavigation:
	extends NavigationService
	var last_route := ""
	var go_count := 0
	var shell_count := 0

	func go_to(route: String) -> void:
		last_route = route
		go_count += 1

	func go_to_shell() -> void:
		shell_count += 1


class FakeLoginRepository:
	extends LoginRepository
	var login_result: LoginResult = LoginResult.new(false, null, "", "Sem resposta do servidor.", "", true)

	func login(_request: LoginRequest) -> LoginResult:
		return login_result

	func refresh(_refresh_token: String) -> LoginResult:
		return login_result

	func logout() -> bool:
		return true


var _storage: PlayerDataStorage
var _store: InitialDataStore
var _navigation: FakeNavigation
var _login_repo: FakeLoginRepository
var _users: FakeUserRepository
var _vm: LoginViewModel


func before_each() -> void:
	_storage = PlayerDataStorage.new(TEST_PATH)
	_storage.clear()
	_store = InitialDataStore.new()
	_navigation = FakeNavigation.new()
	_login_repo = FakeLoginRepository.new()
	_users = FakeUserRepository.new()
	_users.scripted_user = User.new("u-1", "jogador@lal.gg", "Nick")
	var usecase := LoginUseCase.new(_login_repo, _users, SessionStore)
	_vm = LoginViewModel.new(
		usecase,
		_navigation,
		EnterOfflineSessionUseCase.new(
			LocalPlayerDataRepository.new(_storage), SessionStore, _store
		)
	)
	SessionStore.end_session()
	SessionStore.set_online(false)


func after_each() -> void:
	_storage.clear()
	SessionStore.end_session()


func _write_playerdata(nickname: String = "Nick") -> void:
	var user := User.new("u-1", "jogador@lal.gg", nickname, 10, 67, 100, 5, 15, 2, 100, 42)
	assert_true(_storage.save_data(PlayerData.from_user(user)))


func test_connection_failure_with_local_data_enters_offline() -> void:
	_write_playerdata("Nick")

	await _vm.login("jogador@lal.gg", "senha")

	assert_eq(_navigation.shell_count, 1, "entra direto na Shell (sem Loading)")
	assert_eq(_navigation.go_count, 0, "não navega para Loading/LOGIN")
	assert_true(_store.has_user(), "playerData local publicado para a Home")
	assert_eq(_store.get_user().nickname, "Nick")
	assert_false(SessionStore.is_online(), "sessão valida como OFFLINE")
	assert_false(_vm.has_error(), "sem erro: o fallback substitui a mensagem")


func test_connection_failure_without_local_data_stays_on_login() -> void:
	await _vm.login("jogador@lal.gg", "senha")

	assert_eq(_navigation.shell_count, 0, "sem cache local não há modo OFFLINE")
	assert_eq(_navigation.go_count, 0)
	assert_true(_vm.has_error(), "mantém o erro no login (comportamento atual)")


func test_invalid_credentials_never_enter_offline() -> void:
	# Regra: 4xx (credenciais rejeitadas) não é falha de conexão.
	_write_playerdata("Nick")
	_login_repo.login_result = LoginResult.new(false, null, "", "Credenciais inválidas.")

	await _vm.login("jogador@lal.gg", "errada")

	assert_eq(_navigation.shell_count, 0, "senha errada não entra OFFLINE")
	assert_true(_vm.has_error(), "erro exibido e permanece no login")
	assert_eq(_vm.error_message(), "Credenciais inválidas.")
	assert_true(_store.has_user() == false, "nada foi carregado para a Home")


func test_successful_login_goes_to_loading_as_before() -> void:
	_login_repo.login_result = LoginResult.new(true, null, "access", "ok", "refresh")

	await _vm.login("jogador@lal.gg", "senha")

	assert_eq(_navigation.last_route, AppRoutes.LOADING, "fluxo de sucesso intacto")
	assert_eq(_navigation.go_count, 1)
	assert_eq(_navigation.shell_count, 0)
