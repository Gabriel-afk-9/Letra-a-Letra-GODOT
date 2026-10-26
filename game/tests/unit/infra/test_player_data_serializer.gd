extends GutTest


func _make_user() -> User:
	return User.new(
		"u-1", "jogador@lal.gg", "Nick", 10, 67, 100, 5, 15, 2, 100, 42,
		true, "avatar.png", "frame.png", "banner.png"
	)


func _make_data() -> PlayerData:
	return PlayerData.from_user(_make_user())


func _make_raw() -> Dictionary:
	return PlayerDataSerializer.to_dictionary(_make_data())


func test_from_user_maps_profile_fields() -> void:
	var data := _make_data()

	assert_eq(data.player_id, "u-1")
	assert_eq(data.nickname, "Nick")
	assert_eq(data.level, 10)
	assert_eq(data.experience, 67)
	assert_eq(data.coins, 100)
	assert_eq(data.gems, 5)
	assert_eq(data.total_wins, 15)
	assert_eq(data.win_streak, 2)
	assert_eq(data.total_matches, 100)
	assert_eq(data.ranking_points, 42)
	assert_true(data.has_banner)
	assert_eq(data.equipped_avatar, "avatar.png")
	assert_eq(data.equipped_frame, "frame.png")
	assert_eq(data.equipped_banner, "banner.png")
	assert_gt(data.updated_at, 0)


func test_to_dictionary_includes_schema_and_timestamp() -> void:
	var raw := _make_raw()

	assert_eq(raw["schema_version"], PlayerDataSerializer.SCHEMA_VERSION)
	assert_true(raw.has("updated_at"))
	assert_eq(raw["player"]["id"], "u-1")


func test_encoded_payload_has_no_credentials() -> void:
	var text := PlayerDataSerializer.encode(_make_data())

	assert_ne(text, "")
	assert_false(text.contains("token"))
	assert_false(text.contains("password"))
	assert_false(text.contains("email"))
	assert_false(text.contains("jogador@lal.gg"))


func test_roundtrip_preserves_all_fields() -> void:
	var original := _make_data()

	var decoded := PlayerDataSerializer.decode(PlayerDataSerializer.encode(original))

	assert_not_null(decoded)
	assert_eq(decoded.player_id, original.player_id)
	assert_eq(decoded.nickname, original.nickname)
	assert_eq(decoded.level, original.level)
	assert_eq(decoded.experience, original.experience)
	assert_eq(decoded.coins, original.coins)
	assert_eq(decoded.gems, original.gems)
	assert_eq(decoded.total_wins, original.total_wins)
	assert_eq(decoded.win_streak, original.win_streak)
	assert_eq(decoded.total_matches, original.total_matches)
	assert_eq(decoded.ranking_points, original.ranking_points)
	assert_eq(decoded.has_banner, original.has_banner)
	assert_eq(decoded.equipped_avatar, original.equipped_avatar)
	assert_eq(decoded.equipped_frame, original.equipped_frame)
	assert_eq(decoded.equipped_banner, original.equipped_banner)
	assert_eq(decoded.updated_at, original.updated_at)


func test_decode_rejects_empty_and_invalid_json() -> void:
	assert_null(PlayerDataSerializer.decode(""))
	assert_null(PlayerDataSerializer.decode("   "))
	assert_null(PlayerDataSerializer.decode("not json"))
	assert_null(PlayerDataSerializer.decode("[1, 2, 3]"))
	assert_null(PlayerDataSerializer.decode("{}"))


func test_decode_rejects_incompatible_schema() -> void:
	var raw := _make_raw()
	raw["schema_version"] = 99
	assert_null(PlayerDataSerializer.from_dictionary(raw))

	raw = _make_raw()
	raw.erase("schema_version")
	assert_null(PlayerDataSerializer.from_dictionary(raw))

	raw = _make_raw()
	raw["schema_version"] = "1"
	assert_null(PlayerDataSerializer.from_dictionary(raw))


func test_decode_rejects_missing_player_payload() -> void:
	assert_null(PlayerDataSerializer.from_dictionary({"schema_version": 1}))
	assert_null(PlayerDataSerializer.from_dictionary({
		"schema_version": 1,
		"player": "não é dicionário",
	}))


func test_decode_rejects_missing_field() -> void:
	var raw := _make_raw()
	raw["player"].erase("nickname")

	assert_null(PlayerDataSerializer.from_dictionary(raw))


func test_decode_rejects_wrong_field_types() -> void:
	var raw := _make_raw()
	raw["player"]["level"] = "dez"
	assert_null(PlayerDataSerializer.from_dictionary(raw))

	raw = _make_raw()
	raw["player"]["has_banner"] = "sim"
	assert_null(PlayerDataSerializer.from_dictionary(raw))

	raw = _make_raw()
	raw["player"]["id"] = 123
	assert_null(PlayerDataSerializer.from_dictionary(raw))


func test_decode_rejects_incomplete_identity() -> void:
	var raw := _make_raw()
	raw["player"]["id"] = ""
	assert_null(PlayerDataSerializer.from_dictionary(raw))

	raw = _make_raw()
	raw["player"]["nickname"] = "   "
	assert_null(PlayerDataSerializer.from_dictionary(raw))


func test_encode_invalid_data_returns_empty_string() -> void:
	assert_eq(PlayerDataSerializer.encode(null), "")
	assert_eq(PlayerDataSerializer.encode(PlayerData.new()), "")
