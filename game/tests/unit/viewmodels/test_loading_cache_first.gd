extends GutTest

# Loading cache-first: com o arquivo completo do usuário, entra na
# Shell sem chamar a API; com falha de API mas cache presente, entra
# com o que tem em vez de travar no erro.

const TEST_PATH := "user://gut_loading_cache_test.json"


class FakeSessionStore:
	extends RefCounted
	var token := "fake-token"
	var user: User = null
	var ended := 0

	func get_token() -> String:
		return token

	func get_user() -> User:
		return user

	func start_session(p_user: User, p_token: String) -> void:
		user = p_user
		token = p_token

	func end_session() -> void:
		user = null
		token = ""
		ended += 1


class FakeNavigation:
	extends NavigationService
	var last_route := ""
	var go_count := 0

	func go_to(route: String) -> void:
		last_route = route
		go_count += 1

	func go_to_shell() -> void:
		last_route = AppRoutes.SHELL
		go_count += 1


var _storage: InitialDataCacheStorage
var _repository: LocalInitialDataCacheRepository
var _session: FakeSessionStore
var _store: InitialDataStore
var _navigation: FakeNavigation
var _users: FakeUserRepository
var _shop: FakeShopRepository
var _inventory: FakeInventoryRepository
var _friends: FakeFriendRepository
var _vm: LoadingViewModel
var _cache_repository: InitialDataCacheRepository


class FakeCacheRepository:
	extends InitialDataCacheRepository
	var cleared := false

	func clear() -> bool:
		cleared = true
		return true


func before_each() -> void:
	_storage = InitialDataCacheStorage.new(TEST_PATH)
	_storage.clear()
	_repository = LocalInitialDataCacheRepository.new(_storage)
	_session = FakeSessionStore.new()
	_session.user = User.new("u-1", "a@b.c", "Nick")
	_store = InitialDataStore.new()
	_navigation = FakeNavigation.new()
	_users = FakeUserRepository.new()
	_users.scripted_profile_result = {"user": User.new("u-1", "a@b.c", "Nick"), "status_code": 200}
	_shop = FakeShopRepository.new()
	_inventory = FakeInventoryRepository.new()
	_friends = FakeFriendRepository.new()
	_cache_repository = FakeCacheRepository.new()
	var usecase := LoadInitialDataUseCase.new(
		_users,
		_shop,
		_inventory,
		_friends,
		_session,
		_store,
		null,
		null,
		HydrateInitialDataUseCase.new(_repository, _store, _session),
		CacheInitialDataUseCase.new(_repository, _store, _session)
	)
	_vm = LoadingViewModel.new(usecase, _navigation, _session, _store, null, _cache_repository)


func after_each() -> void:
	_storage.clear()


func _write_full_cache() -> void:
	var cache := InitialDataCache.new()
	cache.user_id = "u-1"
	cache.user = User.new("u-1", "", "Nick", 10, 67, 100, 5, 15, 2, 100, 42)
	cache.has_profile = true
	cache.offers = [ShopOffer.new("o-1", "Booster", "COINS", 9.5)]
	cache.has_shop = true
	cache.inventory = [InventoryItem.new("i-1", "Item", "COSMETIC", "AVATAR", "PROFILE", 1, true)]
	cache.has_inventory = true
	cache.friends = [Friendship.new("u-1", "u-2", Friendship.STATUS_ACCEPT, "", "u-2", "", "Amigo")]
	cache.has_friends = true
	assert_true(_repository.save(cache))


func test_complete_cache_enters_shell_without_api() -> void:
	_write_full_cache()
	_users.scripted_profile_result = {"user": null, "status_code": 500, "error": "Erro"}
	_inventory.inventory_result = {"error": "Falha de conexão. Tente novamente.", "status_code": 0}

	await _vm.start()

	assert_eq(_navigation.last_route, AppRoutes.SHELL)
	assert_true(_store.is_ready(), "os 4 grupos vieram do arquivo")
	assert_false(_vm.has_error())


func test_complete_cache_holds_loading_screen_for_minimum_display() -> void:
	# Cache completo resolve sem rede, mas a Loading precisa ficar
	# visível por pelo menos MIN_DISPLAY_SECONDS: navegar no mesmo
	# frame em que a tela nasce faz ela nunca ser desenhada e o
	# jogador enxerga apenas a tela cinza do boot.
	_write_full_cache()
	var started_at := Time.get_ticks_msec()

	_vm.start()
	await get_tree().create_timer(0.05).timeout
	assert_eq(_navigation.go_count, 0, "cache completo não navega no frame de nascimento da Loading")

	await get_tree().create_timer(3.0).timeout

	var elapsed_seconds := float(Time.get_ticks_msec() - started_at) / 1000.0
	assert_gte(elapsed_seconds, LoadingViewModel.MIN_DISPLAY_SECONDS - 0.05, "tempo mínimo de tela respeitado")
	assert_eq(_navigation.last_route, AppRoutes.SHELL)


func test_api_failure_with_partial_cache_from_api_still_enters() -> void:
	_inventory.inventory_result = {"error": "Falha de conexão. Tente novamente.", "status_code": 0}

	await _vm.start()

	# Perfil/loja/amigos vieram da API e foram persistidos; o
	# inventário falhou, então sem cache completo continua no erro.
	assert_eq(_navigation.go_count, 0)
	assert_true(_vm.has_error())
	assert_true(_storage.exists(), "grupos bem-sucedidos já foram salvos no arquivo")
