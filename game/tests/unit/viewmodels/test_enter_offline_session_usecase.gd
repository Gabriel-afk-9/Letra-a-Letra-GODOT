extends GutTest

# Entrada OFFLINE: playerData local válido vira estado da Home;
# dados ausentes/corrompidos nunca entram na aplicação.

const TEST_PATH := "user://gut_offline_entry_test.json"

var _storage: PlayerDataStorage
var _repository: LocalPlayerDataRepository
var _store: InitialDataStore
var _usecase: EnterOfflineSessionUseCase


func before_each() -> void:
	_storage = PlayerDataStorage.new(TEST_PATH)
	_storage.clear()
	_repository = LocalPlayerDataRepository.new(_storage)
	_store = InitialDataStore.new()
	_usecase = EnterOfflineSessionUseCase.new(_repository, SessionStore, _store)
	SessionStore.end_session()
	SessionStore.set_online(false)


func after_each() -> void:
	_storage.clear()
	SessionStore.end_session()


func _valid_data(nickname: String = "Nick") -> PlayerData:
	var user := User.new("u-1", "jogador@lal.gg", nickname, 10, 67, 100, 5, 15, 2, 100, 42)
	return PlayerData.from_user(user)


func test_execute_with_valid_cache_loads_user_and_goes_offline() -> void:
	assert_true(_storage.save_data(_valid_data("Nick")))
	SessionStore.set_online(true)

	var user: User = _usecase.execute()

	assert_not_null(user, "cache válido deve virar User")
	assert_eq(user.nickname, "Nick")
	assert_eq(user.level, 10)
	assert_true(_store.has_user(), "dado publicado no store da Home")
	assert_eq(_store.get_user().nickname, "Nick")
	assert_false(SessionStore.is_online(), "entrada valida como OFFLINE")


func test_execute_without_file_returns_null_and_keeps_state() -> void:
	SessionStore.set_online(true)

	var user: User = _usecase.execute()

	assert_null(user, "sem arquivo não há entrada offline")
	assert_false(_store.has_user(), "store não recebe dado inexistente")
	assert_true(SessionStore.is_online(), "nada mudou no estado")


func test_execute_with_corrupted_file_returns_null() -> void:
	var file := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	file.store_string("{ json corrompido")
	file.close()

	var user: User = _usecase.execute()

	assert_null(user, "dados inválidos nunca entram na aplicação")
	assert_false(_store.has_user())


func test_execute_with_incompatible_file_returns_null() -> void:
	var file := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	file.store_string(JsonSerializer.encode({"schema_version": 99}))
	file.close()

	var user: User = _usecase.execute()

	assert_null(user)
	assert_false(_store.has_user())


func test_execute_without_repository_returns_null() -> void:
	var empty := EnterOfflineSessionUseCase.new(null, SessionStore, _store)

	assert_null(empty.execute())
