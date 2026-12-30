extends GutTest

# Cache dos dados iniciais: salvar (a partir do store+sessão),
# hidratar (arquivo -> store) e a guarda por usuário.

const TEST_PATH := "user://gut_initial_cache_usecase.json"


class FakeSessionStore:
	extends RefCounted
	var user: User = null

	func get_user() -> User:
		return user


var _repository: LocalInitialDataCacheRepository
var _storage: InitialDataCacheStorage
var _store: InitialDataStore
var _session: FakeSessionStore
var _cache_usecase: CacheInitialDataUseCase
var _hydrate_usecase: HydrateInitialDataUseCase


func before_each() -> void:
	_storage = InitialDataCacheStorage.new(TEST_PATH)
	_storage.clear()
	_repository = LocalInitialDataCacheRepository.new(_storage)
	_store = InitialDataStore.new()
	_session = FakeSessionStore.new()
	_session.user = User.new("u-1", "a@b.c", "Nick")
	_cache_usecase = CacheInitialDataUseCase.new(_repository, _store, _session)
	_hydrate_usecase = HydrateInitialDataUseCase.new(_repository, _store, _session)


func after_each() -> void:
	_storage.clear()


func _fill_store() -> void:
	_store.set_user(User.new("u-1", "", "Nick", 10, 67, 100, 5, 15, 2, 100, 42))
	_store.set_offers([ShopOffer.new("o-1", "Booster", "COINS", 9.5)])
	_store.set_inventory([InventoryItem.new("i-1", "Item", "COSMETIC", "AVATAR", "PROFILE", 1, true)])
	_store.set_friends([Friendship.new("u-1", "u-2", Friendship.STATUS_ACCEPT, "", "u-2", "", "Amigo")], 0, 1, 1)
	_store.set_pending([])
	_store.set_sent([])
	_store.mark_friends_loaded()


func test_cache_saves_current_store() -> void:
	_fill_store()

	assert_true(_cache_usecase.execute())

	var saved := _repository.load_cached()
	assert_not_null(saved)
	assert_eq(saved.user_id, "u-1")
	assert_true(saved.has_profile)
	assert_eq(saved.user.nickname, "Nick")
	assert_true(saved.has_shop)
	assert_true(saved.has_inventory)
	assert_true(saved.has_friends)


func test_cache_without_any_group_returns_false_and_writes_nothing() -> void:
	assert_false(_cache_usecase.execute())
	assert_false(FileAccess.file_exists(TEST_PATH))


func test_cache_refuses_profile_of_another_user() -> void:
	_store.set_user(User.new("u-2", "", "Outro"))

	assert_false(_cache_usecase.execute())
	assert_false(FileAccess.file_exists(TEST_PATH))


func test_hydrate_populates_empty_store_per_group() -> void:
	_fill_store()
	assert_true(_cache_usecase.execute())

	var fresh := InitialDataStore.new()
	var hydrate := HydrateInitialDataUseCase.new(_repository, fresh, _session)

	assert_true(hydrate.execute())
	assert_true(fresh.is_ready())
	assert_eq(fresh.get_user().nickname, "Nick")
	assert_eq(fresh.get_offers().size(), 1)
	assert_eq(fresh.get_inventory().size(), 1)
	assert_eq(fresh.get_friends().size(), 1)


func test_hydrate_never_overwrites_groups_already_in_memory() -> void:
	_fill_store()
	assert_true(_cache_usecase.execute())

	_store.set_user(User.new("u-1", "", "Fresco"))
	_store.set_offers([ShopOffer.new("o-2", "Fresca", "COINS", 1.0)])

	assert_false(_hydrate_usecase.execute())
	assert_eq(_store.get_user().nickname, "Fresco")
	assert_eq(_store.get_offers().size(), 1)
	assert_eq((_store.get_offers()[0] as ShopOffer).offer_id, "o-2")


func test_hydrate_ignores_cache_of_another_user() -> void:
	_fill_store()
	assert_true(_cache_usecase.execute())

	_session.user = User.new("u-2", "b@b.c", "Outro")
	var fresh := InitialDataStore.new()
	var hydrate := HydrateInitialDataUseCase.new(_repository, fresh, _session)

	assert_false(hydrate.execute())
	assert_false(fresh.is_ready())


func test_hydrate_without_cache_returns_false() -> void:
	assert_false(_hydrate_usecase.execute())
	assert_false(_store.is_ready())


func test_clear_cache_removes_file() -> void:
	_fill_store()
	assert_true(_cache_usecase.execute())
	assert_true(FileAccess.file_exists(TEST_PATH))

	assert_true(_cache_usecase.clear_cache())
	assert_false(FileAccess.file_exists(TEST_PATH))
