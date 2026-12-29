extends GutTest

# Entrada no jogo: autenticação bem-sucedida = ONLINE; falha de
# refresh encerra a sessão = OFFLINE. Usa o SessionStore real.


class FakeLoginRepository:
	extends LoginRepository
	var login_result: LoginResult = LoginResult.new(false, null, "", "Sem rede.", "", true)
	var refresh_result: LoginResult = LoginResult.new(false, null, "", "Sem rede.", "", true)

	func login(_request: LoginRequest) -> LoginResult:
		return login_result

	func refresh(_refresh_token: String) -> LoginResult:
		return refresh_result

	func logout() -> bool:
		return true


var _login: FakeLoginRepository
var _users: FakeUserRepository


func before_each() -> void:
	_login = FakeLoginRepository.new()
	_users = FakeUserRepository.new()
	_users.scripted_user = User.new("u-1", "jogador@lal.gg", "Nick")
	SessionStore.end_session()
	SessionStore.set_online(false)


func after_each() -> void:
	SessionStore.end_session()


func test_login_success_starts_online() -> void:
	_login.login_result = LoginResult.new(true, null, "access", "ok", "refresh")
	var usecase := LoginUseCase.new(_login, _users, SessionStore)

	var result: LoginResult = await usecase.execute("jogador@lal.gg", "senha")

	assert_true(result.success)
	assert_true(SessionStore.is_online(), "login bem-sucedido inicia ONLINE")


func test_login_failure_stays_offline() -> void:
	_login.login_result = LoginResult.new(false, null, "", "Credenciais inválidas.")
	var usecase := LoginUseCase.new(_login, _users, SessionStore)

	var result: LoginResult = await usecase.execute("jogador@lal.gg", "errada")

	assert_false(result.success)
	assert_false(SessionStore.is_online(), "falha de login não inicia ONLINE")


func test_refresh_success_does_not_promote_online_by_itself() -> void:
	# A promoção OFFLINE → ONLINE é responsabilidade da sincronização da
	# Home (após buscar o playerData), nunca do usecase de refresh. Aqui
	# apenas a sessão/tokens são atualizados.
	SessionStore.start_session(User.new("u-1", "j@x.gg", "Nick"), "stale", "stored-refresh")
	_login.refresh_result = LoginResult.new(true, null, "fresh-access", "ok", "fresh-refresh")
	var usecase := RefreshSessionUseCase.new(_login, _users, SessionStore)

	var result: LoginResult = await usecase.execute()

	assert_true(result.success)
	assert_eq(SessionStore.get_token(), "fresh-access", "access token renovado")
	assert_false(SessionStore.is_online(), "refresh sozinho não promove ONLINE")


func test_refresh_failure_ends_session_offline() -> void:
	# Sessão restaurada localmente + refresh recusado → encerra tudo
	# e o estado volta/continua OFFLINE.
	SessionStore.start_session(User.new("u-1", "j@x.gg", "Nick"), "stale", "stored-refresh")
	SessionStore.set_online(true)
	_login.refresh_result = LoginResult.new(false, null, "", "Refresh expirado.")
	var usecase := RefreshSessionUseCase.new(_login, _users, SessionStore)

	var result: LoginResult = await usecase.execute()

	assert_false(result.success)
	assert_false(SessionStore.is_online(), "refresh falho deixa a sessão OFFLINE")
	assert_false(SessionStore.is_authenticated())
