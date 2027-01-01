extends GutTest

# Login com Google (ID token -> POST /user/auth/google) e convidado
# (POST /user/auth/guest) na tela inicial: sucesso abre sessão ONLINE e
# navega para LOADING; cancelamento token="" mostra erro PT-BR sem rede;
# rejeição da API (401) mantém o usuário na main com a mensagem da API.


class FakeLoginRepository:
	extends LoginRepository
	var google_result: LoginResult = LoginResult.new(true, null, "access-google", "ok", "refresh-google")
	var guest_result: LoginResult = LoginResult.new(true, null, "access-guest", "ok", "refresh-guest")
	var last_google_token: String = ""
	var google_calls: int = 0
	var guest_calls: int = 0

	func google_login(id_token: String) -> LoginResult:
		google_calls += 1
		last_google_token = id_token
		return google_result

	func guest_login() -> LoginResult:
		guest_calls += 1
		return guest_result

	func login(_request: LoginRequest) -> LoginResult:
		return LoginResult.new(false, null, "", "não usado")

	func refresh(_refresh_token: String) -> LoginResult:
		return LoginResult.new(false, null, "", "não usado")

	func logout() -> bool:
		return true


class FakeSessionStore:
	extends RefCounted
	var user: User = null
	var token := ""
	var refresh := ""
	var online := false

	func is_authenticated() -> bool:
		return user != null and not token.is_empty()

	func get_token() -> String:
		return token

	func has_refresh_token() -> bool:
		return not refresh.is_empty()

	func set_online(value: bool) -> void:
		online = value

	func start_session(p_user: User, p_token: String, p_refresh: String = "") -> void:
		user = p_user
		token = p_token
		if not p_refresh.is_empty():
			refresh = p_refresh


class FakeNavigation:
	extends NavigationService
	var last_route := ""
	var go_count := 0

	func go_to(route: String) -> void:
		last_route = route
		go_count += 1


var _login: FakeLoginRepository
var _provider: FakeGoogleTokenProvider
var _users: FakeUserRepository
var _session: FakeSessionStore
var _navigation: FakeNavigation
var _vm: MainViewModel


func before_each() -> void:
	_login = FakeLoginRepository.new()
	_provider = FakeGoogleTokenProvider.new()
	_users = FakeUserRepository.new()
	_users.scripted_user = User.new("u-1", "jogador@lal.gg", "Nick")
	_session = FakeSessionStore.new()
	_navigation = FakeNavigation.new()

	var establish := EstablishSessionUseCase.new(_users, _session)
	var google := GoogleLoginUseCase.new(_provider, _login, establish)
	var guest := GuestLoginUseCase.new(_login, establish)
	_vm = MainViewModel.new(_navigation, null, _session, null, google, guest)


func test_google_success_sends_id_token_and_goes_to_loading() -> void:
	_provider.scripted_token = "id.token.jwt"

	await _vm.login_with_google()

	assert_eq(_login.last_google_token, "id.token.jwt", "ID token encaminhado à API")
	assert_eq(_login.google_calls, 1)
	assert_eq(_session.token, "access-google")
	assert_true(_session.online, "login Google = sessão ONLINE")
	assert_eq(_navigation.last_route, AppRoutes.LOADING)
	assert_eq(_navigation.go_count, 1)
	assert_false(_vm.is_loading(), "loading encerrado no sucesso")
	assert_false(_vm.has_error())


func test_google_cancel_shows_error_without_calling_api() -> void:
	_provider.scripted_token = ""

	await _vm.login_with_google()

	assert_eq(_login.google_calls, 0, "cancelamento não chama a API")
	assert_eq(_navigation.go_count, 0)
	assert_true(_vm.has_error())
	assert_eq(_vm.error_message(), "Login com Google cancelado.")
	assert_false(_vm.is_loading(), "loading encerrado no cancelamento")


func test_google_provider_failure_shows_provider_error_without_calling_api() -> void:
	# Token "" COM last_error preenchido (falha real do plugin, não
	# cancelamento): a mensagem concreta do provedor tem de chegar à UI.
	_provider.scripted_token = ""
	_provider.scripted_error = "Configuração do login Google inválida. Contate o suporte."

	await _vm.login_with_google()

	assert_eq(_login.google_calls, 0, "sem token, API não é chamada")
	assert_eq(_navigation.go_count, 0)
	assert_true(_vm.has_error())
	assert_eq(_vm.error_message(), "Configuração do login Google inválida. Contate o suporte.")
	assert_false(_vm.is_loading(), "loading encerrado na falha do provedor")


func test_google_rejected_token_stays_on_main_with_api_message() -> void:
	_provider.scripted_token = "token-rejeitado"
	_login.google_result = LoginResult.new(false, null, "", "Token do Google inválido.")

	await _vm.login_with_google()

	assert_eq(_navigation.go_count, 0)
	assert_true(_vm.has_error())
	assert_eq(_vm.error_message(), "Token do Google inválido.")
	assert_false(_vm.is_loading(), "loading encerrado na rejeição")
	assert_eq(_session.token, "", "nenhuma sessão aberta")


func test_guest_success_goes_to_loading() -> void:
	await _vm.continue_as_guest()

	assert_eq(_login.guest_calls, 1)
	assert_eq(_session.token, "access-guest")
	assert_true(_session.online, "convidado online = sessão ONLINE")
	assert_eq(_navigation.last_route, AppRoutes.LOADING)
	assert_false(_vm.is_loading())


func test_guest_failure_stays_on_main_with_error() -> void:
	_login.guest_result = LoginResult.new(false, null, "", "Sem conexão com o servidor.", "", true)

	await _vm.continue_as_guest()

	assert_eq(_navigation.go_count, 0)
	assert_true(_vm.has_error())
	assert_eq(_vm.error_message(), "Sem conexão com o servidor.")
	assert_false(_vm.is_loading(), "loading encerrado na falha")


func test_google_double_tap_is_guarded_by_loading() -> void:
	_provider.scripted_token = "id.token.jwt"
	_provider.suspend_until_frame = true

	# Primeiro toque: fica pendente aguardando o provedor (navegador/contas).
	_vm.login_with_google()

	# Segundo toque enquanto o primeiro ainda processa: deve ser ignorado
	# pelo guarda síncrono do viewmodel (sem segunda chamada ao provedor).
	_vm.login_with_google()

	# Espera o provedor liberar e o primeiro login concluir.
	await _provider._released
	await get_tree().process_frame

	assert_eq(_provider.get_id_token_calls, 1, "um único login em andamento por vez")
	assert_eq(_login.google_calls, 1, "uma única chamada à API")
	assert_eq(_navigation.go_count, 1, "navega uma vez só, ao concluir")
