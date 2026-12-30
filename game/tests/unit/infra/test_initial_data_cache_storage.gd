extends GutTest

const TEST_PATH := "user://gut_initial_cache_test.json"

var _storage: InitialDataCacheStorage


class FailingWriteStorage:
	extends InitialDataCacheStorage

	func _write_text(_path: String, _text: String) -> bool:
		return false


func before_each() -> void:
	_storage = InitialDataCacheStorage.new(TEST_PATH)
	_storage.clear()


func after_each() -> void:
	_storage.clear()


func _make_cache(nickname: String = "Nick") -> InitialDataCache:
	var cache := InitialDataCache.new()
	cache.user_id = "u-1"
	cache.updated_at = 1700000000
	cache.user = User.new("u-1", "", nickname, 10, 67, 100, 5, 15, 2, 100, 42)
	cache.has_profile = true
	cache.offers = [ShopOffer.new("o-1", "Booster", "COINS", 9.5)]
	cache.has_shop = true
	return cache


func _write_raw(text: String) -> void:
	var file := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func test_save_and_load_roundtrip() -> void:
	assert_false(_storage.exists())
	assert_null(_storage.load_cache())

	assert_true(_storage.save_cache(_make_cache("Nick")))

	assert_true(FileAccess.file_exists(TEST_PATH))
	assert_false(FileAccess.file_exists(TEST_PATH + InitialDataCacheStorage.TEMP_SUFFIX))
	var raw := JsonSerializer.decode(FileAccess.get_file_as_string(TEST_PATH))
	assert_eq(int(raw["schema_version"]), InitialDataCacheSerializer.SCHEMA_VERSION)
	assert_eq(raw["user_id"], "u-1")

	var loaded := _storage.load_cache()
	assert_not_null(loaded)
	assert_eq(loaded.user.nickname, "Nick")
	assert_eq(loaded.offers.size(), 1)


func test_save_updates_existing_file() -> void:
	assert_true(_storage.save_cache(_make_cache("Antigo")))
	assert_true(_storage.save_cache(_make_cache("Novo")))

	var loaded := _storage.load_cache()
	assert_not_null(loaded)
	assert_eq(loaded.user.nickname, "Novo")


func test_load_empty_and_invalid_return_null() -> void:
	_write_raw("")
	assert_null(_storage.load_cache())

	_write_raw("{ isto não é json")
	assert_null(_storage.load_cache())

	_write_raw(JsonSerializer.encode({"schema_version": 99, "user_id": "u-1"}))
	assert_null(_storage.load_cache())


func test_write_failure_returns_false_and_keeps_previous_file() -> void:
	assert_true(_storage.save_cache(_make_cache("Nick")))

	var failing := FailingWriteStorage.new(TEST_PATH)
	assert_false(failing.save_cache(_make_cache("Outro")))

	var loaded := _storage.load_cache()
	assert_not_null(loaded)
	assert_eq(loaded.user.nickname, "Nick")


func test_save_with_invalid_path_returns_false() -> void:
	var storage := InitialDataCacheStorage.new("user://gut_missing_dir/initial_cache.json")
	assert_false(storage.save_cache(_make_cache()))


func test_clear_removes_file() -> void:
	assert_true(_storage.save_cache(_make_cache()))

	assert_true(_storage.clear())
	assert_false(_storage.exists())
	assert_true(_storage.clear())
