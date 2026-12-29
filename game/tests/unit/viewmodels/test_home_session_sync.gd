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


class FailingAfterRefreshUserRepository:
	extends FakeUserRepository

	func fetch_current_user(access_token: String) -> User:
		fetch_current_user_calls += 1
		# A falha simulada é de busca, não de autenticação: a segunda
		# chamada (pós-refresh) devolve null, como se a API estivesse
		# indisponível depois de renovada a sessão.
		if not str(access_token).is_empty() and access_token == SessionStore.get_token():
			return null
		return scripted_user


# Inner class local (padrão dos demais testes): o refresh reutilizado
# pela Home é falso e apenas registra as chamadas.
class FakeLoginRepository:
	extends LoginRepository
	var refresh_result: LoginResult = LoginResult.new(false, null, "", "Sem sessão.")
	var refresh_calls: Array = []

	func refresh(refresh_token: String) -> LoginResult:
		refresh_calls.append(refresh_token)
		return refresh_result

	func logout() -> bool:
		return true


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
	return _make_vm_with_refresh(user_repository, null)


func _make_vm_with_refresh(
	user_repository: UserRepository,
	refresh_repository: LoginRepository
) -> HomeViewModel:
	var usecase := GetCurrentUserUseCase.new(user_repository, SessionStore)
	var refresh_usecase: RefreshSessionUseCase = null
	if refresh_repository != null:
		refresh_usecase = RefreshSessionUseCase.new(
			refresh_repository,
			user_repository,
			SessionStore
		)
	return HomeViewModel.new(
		usecase,
		NavigationService.new(),
		_store,
		null,
		SessionStore,
		null,
		CachePlayerDataUseCase.new(LocalPlayerDataRepository.new(_storage)),
		refresh_usecase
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


func test_offline_without_access_token_refreshes_before_fetch() -> void:
	# Regra de ouro: OFFLINE → Home → refresh → novo access token →
	# API → playerData → persistência → ONLINE. Sem access token mas
	# com refresh armazenado, a sincronização renova a sessão antes de
	# buscar os dados.
	var refresh_repo := FakeLoginRepository.new()
	refresh_repo.refresh_result = LoginResult.new(
		true, null, "fresh-access", "ok", "fresh-refresh"
	)
	_vm = _make_vm_with_refresh(_users, refresh_repo)
	_write_file("Antigo", 1)
	_seed_store("Antigo", 1)
	# OFFLINE, com refresh, mas sem access token válido em memória.
	SessionStore.start_session(_api_user(), "", "stored-refresh")
	SessionStore.set_online(false)

	await _vm.load_initial()

	assert_eq(refresh_repo.refresh_calls, ["stored-refresh"], "refresh tentado primeiro")
	assert_true(_users.fetch_current_user_calls >= 1, "busca após o refresh")
	assert_eq(SessionStore.get_token(), "fresh-access", "novo access token aplicado")
	assert_true(SessionStore.is_online(), "OFFLINE + refresh + busca OK = ONLINE")
	var cached := _storage.load_data()
	assert_eq(cached.nickname, "Novo", "playerData da API persistido localmente")


func test_offline_without_access_token_and_refresh_failure_stays_offline() -> void:
	var refresh_repo := FakeLoginRepository.new()
	refresh_repo.refresh_result = LoginResult.new(
		false, null, "", "Sem rede do servidor.", "", true
	)
	_vm = _make_vm_with_refresh(_users, refresh_repo)
	_write_file("Antigo", 1)
	_seed_store("Antigo", 1)
	SessionStore.start_session(_api_user(), "", "stored-refresh")
	SessionStore.set_online(false)

	await _vm.load_initial()

	assert_false(SessionStore.is_online(), "refresh falho mantém OFFLINE")
	assert_eq(_vm.profile().nickname, "Antigo", "fallback para playerData local")
	var cached := _storage.load_data()
	assert_eq(cached.nickname, "Antigo", "arquivo local intacto")


func test_offline_refresh_success_but_fetch_failure_stays_offline() -> void:
	# OFFLINE + refresh OK, mas a busca do playerData falha: permanece
	# OFFLINE (a promoção exige refresh E busca bem-sucedidos). O fake
	# retorna o access token novo só uma vez — na segunda chamada ele já
	# foi aplicado, então simular falha exige um fake específico.
	var refresh_repo := FakeLoginRepository.new()
	refresh_repo.refresh_result = LoginResult.new(
		true, null, "fresh-access", "ok", "fresh-refresh"
	)
	var failing_users := FailingAfterRefreshUserRepository.new()
	failing_users.scripted_user = _api_user("Novo", 20)
	_vm = _make_vm_with_refresh(failing_users, refresh_repo)
	_write_file("Antigo", 1)
	_seed_store("Antigo", 1)
	SessionStore.start_session(_api_user(), "", "stored-refresh")
	SessionStore.set_online(false)

	await _vm.load_initial()

	assert_true(refresh_repo.refresh_calls.size() >= 1, "refresh foi tentado")
	assert_false(SessionStore.is_online(), "refresh sozinho não promove")
	assert_eq(_vm.profile().nickname, "Antigo", "fallback local")
	var cached := _storage.load_data()
	assert_eq(cached.nickname, "Antigo", "arquivo local não é sobrescrito")


func test_offline_refresh_rotation_applies_new_token() -> void:
	var refresh_repo := FakeLoginRepository.new()
	refresh_repo.refresh_result = LoginResult.new(
		true, null, "fresh-access", "ok", "rotated-refresh"
	)
	_vm = _make_vm_with_refresh(_users, refresh_repo)
	_seed_store("Antigo", 1)
	SessionStore.start_session(_api_user(), "", "stored-refresh")
	SessionStore.set_online(false)

	await _vm.load_initial()

	assert_eq(SessionStore.get_token(), "fresh-access", "access rotacionado")
	assert_eq(SessionStore.get_refresh_token(), "rotated-refresh", "refresh rotacionado")
	assert_true(SessionStore.is_online(), "rotação + busca OK = ONLINE")


func test_offline_with_restored_access_token_still_refreshes_before_fetch() -> void:
	# Cenário real do Problema 3: a sessão restaurada deixa um access
	# token (possivelmente expirado) junto do refresh token. OFFLINE na
	# Home deve renovar antes de buscar — presença de access token não
	# significa token válido.
	var refresh_repo := FakeLoginRepository.new()
	refresh_repo.refresh_result = LoginResult.new(
		true, null, "fresh-access", "ok", "fresh-refresh"
	)
	_vm = _make_vm_with_refresh(_users, refresh_repo)
	_write_file("Antigo", 1)
	_seed_store("Antigo", 1)
	_start_offline_with_token()

	await _vm.load_initial()

	assert_eq(refresh_repo.refresh_calls, ["refresh"], "renova mesmo com access token presente")
	assert_true(_users.fetch_current_user_calls >= 1, "busca após o refresh")
	assert_eq(SessionStore.get_token(), "fresh-access", "access token renovado")
	assert_true(SessionStore.is_online(), "OFFLINE + refresh + busca OK = ONLINE")
	var cached := _storage.load_data()
	assert_eq(cached.nickname, "Novo", "playerData da API persistido")


func test_offline_with_restored_access_and_refresh_failure_stays_offline() -> void:
	# Rede indisponível: refresh falha (connection_error preserva os
	# tokens) e a busca também falha. A Home fica OFFLINE sobre o
	# playerData local, com a sessão restaurada intacta para a próxima
	# tentativa quando a rede voltar.
	var refresh_repo := FakeLoginRepository.new()
	refresh_repo.refresh_result = LoginResult.new(
		false, null, "", "Sem resposta do servidor.", "", true
	)
	_vm = _make_vm_with_refresh(_users, refresh_repo)
	_write_file("Antigo", 1)
	_seed_store("Antigo", 1)
	_start_offline_with_token()
	_users.scripted_user = null

	await _vm.load_initial()

	assert_eq(refresh_repo.refresh_calls, ["refresh"], "tentou renovar primeiro")
	assert_false(SessionStore.is_online(), "falha mantém OFFLINE")
	assert_eq(SessionStore.get_token(), "access", "access token preservado na falha")
	assert_eq(SessionStore.get_refresh_token(), "refresh", "refresh token preservado")
	assert_eq(_vm.profile().nickname, "Antigo", "fallback local")
	var cached := _storage.load_data()
	assert_eq(cached.nickname, "Antigo", "arquivo local intacto")


func test_online_entry_does_not_attempt_refresh() -> void:
	# ONLINE na Home: apenas a busca é feita. Sem refresh extra não há
	# latência adicional no caminho normal e a regra de ouro permanece
	# intocada (a sincronização decide, nunca o refresh).
	var refresh_repo := FakeLoginRepository.new()
	_vm = _make_vm_with_refresh(_users, refresh_repo)
	_start_online()
	_seed_store("Antigo", 1)

	await _vm.load_initial()

	assert_true(refresh_repo.refresh_calls.is_empty(), "ONLINE não renova na Home")
	assert_eq(_users.fetch_current_user_calls, 1, "apenas a busca é feita")
	assert_true(SessionStore.is_online())


func test_sync_failure_never_overwrites_valid_local_playerdata() -> void:
	_write_file("Antigo", 1)
	_users.scripted_user = null
	_start_online()

	await _vm.load_initial()

	var cached := _storage.load_data()
	assert_eq(cached.nickname, "Antigo", "arquivo válido preservado na falha")


func test_offline_without_any_token_does_not_call_refresh() -> void:
	# Sem refresh armazenado não há como autenticar: a Home não deve
	# sequer tentar o refresh e permanece OFFLINE com o dado local.
	var refresh_repo := FakeLoginRepository.new()
	_vm = _make_vm_with_refresh(_users, refresh_repo)
	_write_file("Antigo", 1)
	_seed_store("Antigo", 1)
	SessionStore.end_session()

	await _vm.load_initial()

	assert_true(refresh_repo.refresh_calls.is_empty(), "sem refresh token, sem chamada")
	assert_false(SessionStore.is_online())


func test_loading_always_closes_even_when_sync_fails() -> void:
	_start_online()
	_users.scripted_user = null

	await _vm.load_initial()

	assert_false(_vm.is_loading(), "loading encerra no caminho de falha")


func test_loading_always_closes_on_success() -> void:
	_start_online()

	await _vm.load_initial()

	assert_false(_vm.is_loading(), "loading encerra no caminho de sucesso")
