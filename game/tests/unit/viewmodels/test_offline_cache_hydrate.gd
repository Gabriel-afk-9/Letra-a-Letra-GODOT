extends GutTest

# Entrada OFFLINE pelo login: além do perfil (playerdata), os demais
# grupos vêm do arquivo de cache dos dados iniciais.

const PLAYERDATA_PATH := "user://gut_offline_hydrate_playerdata.json"
const CACHE_PATH := "user://gut_offline_hydrate_cache.json"


var _player_storage: PlayerDataStorage
var _player_repo: LocalPlayerDataRepository
var _cache_storage: InitialDataCacheStorage
var _cache_repo: LocalInitialDataCacheRepository
var _store: InitialDataStore
var _usecase: EnterOfflineSessionUseCase


func before_each() -> void:
	_player_storage = PlayerDataStorage.new(PLAYERDATA_PATH)
	_player_storage.clear()
	_player_repo = LocalPlayerDataRepository.new(_player_storage)
	_cache_storage = InitialDataCacheStorage.new(CACHE_PATH)
	_cache_storage.clear()
	_cache_repo = LocalInitialDataCacheRepository.new(_cache_storage)
	_store = InitialDataStore.new()
	SessionStore.end_session()
	SessionStore.start_session(User.new("u-1", "", "Nick"), "token", "refresh")
	SessionStore.set_online(true)

	var user := User.new("u-1", "jogador@lal.gg", "Nick", 10, 67, 100, 5, 15, 2, 100, 42)
	assert_true(_player_storage.save_data(PlayerData.from_user(user)))

	_usecase = EnterOfflineSessionUseCase.new(
		_player_repo,
		SessionStore,
		_store,
		HydrateInitialDataUseCase.new(_cache_repo, _store, SessionStore)
	)


func after_each() -> void:
	_player_storage.clear()
	_cache_storage.clear()
	SessionStore.end_session()


func test_offline_enters_with_full_cache() -> void:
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
	assert_true(_cache_repo.save(cache))

	var user := _usecase.execute()

	assert_not_null(user)
	assert_eq(user.nickname, "Nick")
	assert_false(SessionStore.is_online(), "sessão continua OFFLINE")
	assert_true(_store.is_ready(), "os 4 grupos disponíveis offline")
	assert_eq(_store.get_friends().size(), 1)
