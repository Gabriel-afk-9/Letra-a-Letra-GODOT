extends GutTest

const TEST_PATH := "user://gut_playerdata_test.json"

var _storage: PlayerDataStorage


class FailingWriteStorage:
	extends PlayerDataStorage

	func _write_text(_path: String, _text: String) -> bool:
		return false


class FailingReadStorage:
	extends PlayerDataStorage

	func _read_text(_path: String) -> String:
		return ""


func before_each() -> void:
	_storage = PlayerDataStorage.new(TEST_PATH)
	_storage.clear()


func after_each() -> void:
	_storage.clear()


func _make_data(nickname: String = "Nick", level: int = 10) -> PlayerData:
	var user := User.new("u-1", "jogador@lal.gg", nickname, level, 67, 100, 5, 15, 2, 100, 42)
	return PlayerData.from_user(user)


func _write_raw(text: String) -> void:
	var file := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func test_save_creates_file_with_schema() -> void:
	assert_false(_storage.exists())

	assert_true(_storage.save_data(_make_data()))

	assert_true(FileAccess.file_exists(TEST_PATH))
	var raw := JsonSerializer.decode(FileAccess.get_file_as_string(TEST_PATH))
	assert_eq(int(raw["schema_version"]), PlayerDataSerializer.SCHEMA_VERSION)
	assert_eq(raw["player"]["id"], "u-1")
	assert_false(FileAccess.file_exists(TEST_PATH + PlayerDataStorage.TEMP_SUFFIX))


func test_save_updates_existing_file() -> void:
	assert_true(_storage.save_data(_make_data("Antigo", 1)))
	assert_true(_storage.save_data(_make_data("Novo", 20)))

	var loaded := _storage.load_data()

	assert_not_null(loaded)
	assert_eq(loaded.nickname, "Novo")
	assert_eq(loaded.level, 20)


func test_load_missing_file_returns_null() -> void:
	assert_null(_storage.load_data())


func test_load_empty_file_returns_null() -> void:
	_write_raw("")

	assert_null(_storage.load_data())


func test_load_invalid_json_returns_null() -> void:
	_write_raw("{ isto não é json")

	assert_null(_storage.load_data())


func test_load_incompatible_structure_returns_null() -> void:
	_write_raw(JsonSerializer.encode({"schema_version": 99, "player": {"id": "u-1"}}))

	assert_null(_storage.load_data())


func test_save_invalid_data_does_not_overwrite_valid_file() -> void:
	assert_true(_storage.save_data(_make_data("Nick")))

	assert_false(_storage.save_data(PlayerData.new()))
	assert_false(_storage.save_data(null))
	var invalid := _make_data()
	invalid.nickname = ""
	assert_false(_storage.save_data(invalid))

	var loaded := _storage.load_data()
	assert_not_null(loaded)
	assert_eq(loaded.nickname, "Nick")


func test_write_failure_returns_false_and_keeps_previous_file() -> void:
	assert_true(_storage.save_data(_make_data("Nick")))

	var failing := FailingWriteStorage.new(TEST_PATH)

	assert_false(failing.save_data(_make_data("Outro")))
	var loaded := _storage.load_data()
	assert_not_null(loaded)
	assert_eq(loaded.nickname, "Nick")


func test_read_failure_returns_null() -> void:
	assert_true(_storage.save_data(_make_data()))

	var failing := FailingReadStorage.new(TEST_PATH)

	assert_null(failing.load_data())


func test_save_with_invalid_path_returns_false() -> void:
	var storage := PlayerDataStorage.new("user://gut_missing_dir/playerdata.json")

	assert_false(storage.save_data(_make_data()))


func test_clear_removes_file() -> void:
	assert_true(_storage.save_data(_make_data()))

	assert_true(_storage.clear())

	assert_false(_storage.exists())
	assert_true(_storage.clear())
