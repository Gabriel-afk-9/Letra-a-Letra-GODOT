extends GutTest


func _make_cache() -> InitialDataCache:
	var cache := InitialDataCache.new()
	cache.user_id = "u-1"
	cache.updated_at = 1700000000
	cache.user = User.new("u-1", "jogador@lal.gg", "Nick", 10, 67, 100, 5, 15, 2, 100, 42, true, "avatar1", "frame1", "banner1")
	cache.has_profile = true
	cache.offers = [ShopOffer.new("o-1", "Booster", "COINS", 9.5, [{"items": []}], true, true, false, "", "2026-01-01")]
	cache.has_shop = true
	cache.inventory = [InventoryItem.new("i-1", "Avatar Azul", "COSMETIC", "AVATAR", "PROFILE", 2, true, "", "", "avatars/azul.png")]
	cache.has_inventory = true
	cache.friends = [Friendship.new("u-1", "u-2", Friendship.STATUS_ACCEPT, "2026-01-02", "u-2", Friendship.DIRECTION_RECEIVED, "Amigo", [{"type": "AVATAR", "name": "a1"}])]
	cache.pending = [Friendship.new("u-3", "u-1", Friendship.STATUS_PENDING, "2026-01-03", "u-3", Friendship.DIRECTION_SENT, "Pendente", [])]
	cache.sent = [Friendship.new("u-1", "u-4", Friendship.STATUS_PENDING, "2026-01-04", "u-4", Friendship.DIRECTION_SENT, "Enviado", [])]
	cache.friends_page = 2
	cache.friends_total_pages = 5
	cache.friends_total_elements = 27
	cache.has_friends = true
	return cache


func test_roundtrip_preserves_all_groups() -> void:
	var restored := InitialDataCacheSerializer.from_dictionary(InitialDataCacheSerializer.to_dictionary(_make_cache()))

	assert_not_null(restored)
	assert_eq(restored.user_id, "u-1")
	assert_eq(restored.updated_at, 1700000000)
	assert_true(restored.has_profile)
	assert_eq(restored.user.id, "u-1")
	assert_eq(restored.user.nickname, "Nick")
	assert_eq(restored.user.level, 10)
	assert_eq(restored.user.coins, 100)
	assert_true(restored.user.has_banner)
	assert_eq(restored.user.equipped_avatar, "avatar1")
	assert_eq(restored.user.email, "")
	assert_true(restored.has_shop)
	assert_eq(restored.offers.size(), 1)
	assert_eq(restored.offers[0].offer_id, "o-1")
	assert_eq(restored.offers[0].price, 9.5)
	assert_true(restored.has_inventory)
	assert_eq(restored.inventory.size(), 1)
	assert_eq(restored.inventory[0].name, "Avatar Azul")
	assert_true(restored.inventory[0].equipped)
	assert_true(restored.has_friends)
	assert_eq(restored.friends.size(), 1)
	assert_eq(restored.friends[0].nickname, "Amigo")
	assert_eq(restored.friends[0].friend_id, "u-2")
	assert_eq(restored.friends_page, 2)
	assert_eq(restored.friends_total_pages, 5)
	assert_eq(restored.friends_total_elements, 27)
	assert_eq(restored.pending.size(), 1)
	assert_eq(restored.sent.size(), 1)


func test_encode_never_persists_email() -> void:
	var text := InitialDataCacheSerializer.encode(_make_cache())

	assert_false(text.contains("jogador@lal.gg"))
	assert_false(text.contains("email"))


func test_partial_groups_roundtrip() -> void:
	var cache := InitialDataCache.new()
	cache.user_id = "u-9"
	cache.offers = []
	cache.has_shop = true

	var restored := InitialDataCacheSerializer.from_dictionary(InitialDataCacheSerializer.to_dictionary(cache))

	assert_not_null(restored)
	assert_false(restored.has_profile)
	assert_true(restored.has_shop)
	assert_false(restored.has_inventory)
	assert_false(restored.has_friends)


func test_invalid_payloads_return_null() -> void:
	assert_null(InitialDataCacheSerializer.from_dictionary({}))
	assert_null(InitialDataCacheSerializer.from_dictionary({"schema_version": 99, "user_id": "u-1", "profile": null, "offers": null, "inventory": null, "friends": null}))
	assert_null(InitialDataCacheSerializer.from_dictionary({"schema_version": 1, "user_id": "", "profile": null, "offers": null, "inventory": null, "friends": null}))


func test_corrupt_group_rejects_whole_payload() -> void:
	var raw := InitialDataCacheSerializer.to_dictionary(_make_cache())
	raw["offers"] = [{"offerId": ""}]

	assert_null(InitialDataCacheSerializer.from_dictionary(raw))
