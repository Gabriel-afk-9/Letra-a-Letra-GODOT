extends RefCounted
class_name InitialDataCacheSerializer

# Único ponto de serialização/desserialização do cache dos dados
# iniciais. Qualquer payload inválido, incompatível ou incompleto
# resulta em null, de modo que um arquivo corrompido nunca vira
# estado da aplicação (mesma regra do PlayerDataSerializer).

const SCHEMA_VERSION := 1

const SCHEMA_KEY := "schema_version"
const USER_ID_KEY := "user_id"
const UPDATED_AT_KEY := "updated_at"
const PROFILE_KEY := "profile"
const OFFERS_KEY := "offers"
const INVENTORY_KEY := "inventory"
const FRIENDS_KEY := "friends"
const FRIENDS_PAGE_KEY := "friends_page"
const FRIENDS_TOTAL_PAGES_KEY := "friends_total_pages"
const FRIENDS_TOTAL_ELEMENTS_KEY := "friends_total_elements"
const PENDING_KEY := "pending"
const SENT_KEY := "sent"

const GROUP_KEYS := [
	PROFILE_KEY,
	OFFERS_KEY,
	INVENTORY_KEY,
	FRIENDS_KEY,
]


static func encode(cache: InitialDataCache) -> String:
	if cache == null:
		return ""
	return JsonSerializer.encode(to_dictionary(cache))


static func decode(text: String) -> InitialDataCache:
	if text.strip_edges().is_empty():
		return null
	return from_dictionary(JsonSerializer.decode(text))


static func to_dictionary(cache: InitialDataCache) -> Dictionary:
	if cache == null:
		return {}
	return {
		SCHEMA_KEY: SCHEMA_VERSION,
		USER_ID_KEY: cache.user_id,
		UPDATED_AT_KEY: cache.updated_at,
		PROFILE_KEY: _user_to_dictionary(cache.user) if cache.has_profile else null,
		OFFERS_KEY: _offers_to_array(cache.offers) if cache.has_shop else null,
		INVENTORY_KEY: _items_to_array(cache.inventory) if cache.has_inventory else null,
		FRIENDS_KEY: _friends_to_dictionary(cache) if cache.has_friends else null,
	}


static func from_dictionary(raw: Dictionary) -> InitialDataCache:
	if raw.is_empty():
		return null
	if not _is_supported_schema(raw.get(SCHEMA_KEY)):
		return null

	var cache := InitialDataCache.new()
	cache.updated_at = int(raw.get(UPDATED_AT_KEY, 0))

	var user_id_variant = raw.get(USER_ID_KEY)
	if typeof(user_id_variant) != TYPE_STRING:
		return null
	cache.user_id = user_id_variant
	if cache.user_id.strip_edges().is_empty():
		return null

	if not _decode_profile(raw.get(PROFILE_KEY), cache):
		return null
	if not _decode_offers(raw.get(OFFERS_KEY), cache):
		return null
	if not _decode_inventory(raw.get(INVENTORY_KEY), cache):
		return null
	if not _decode_friends(raw.get(FRIENDS_KEY), cache):
		return null

	if not cache.has_profile and not cache.has_shop and not cache.has_inventory and not cache.has_friends:
		return null
	if cache.has_profile and (cache.user == null or cache.user.id != cache.user_id):
		return null
	return cache


static func _user_to_dictionary(user: User) -> Dictionary:
	if user == null:
		return {}
	var data := user.to_dictionary()
	data.erase("email")
	return data


static func _offers_to_array(offers: Array) -> Array:
	var result: Array = []
	for item_variant in offers:
		var offer := item_variant as ShopOffer
		if offer != null:
			result.append(offer.to_dictionary())
	return result


static func _items_to_array(items: Array) -> Array:
	var result: Array = []
	for item_variant in items:
		var item := item_variant as InventoryItem
		if item != null:
			result.append(item.to_dictionary())
	return result


static func _friends_to_dictionary(cache: InitialDataCache) -> Dictionary:
	var friends: Array = []
	for item_variant in cache.friends:
		var friendship := item_variant as Friendship
		if friendship != null:
			friends.append(friendship.to_dictionary())
	var pending: Array = []
	for item_variant in cache.pending:
		var friendship := item_variant as Friendship
		if friendship != null:
			pending.append(friendship.to_dictionary())
	var sent: Array = []
	for item_variant in cache.sent:
		var friendship := item_variant as Friendship
		if friendship != null:
			sent.append(friendship.to_dictionary())
	return {
		FRIENDS_KEY: friends,
		FRIENDS_PAGE_KEY: cache.friends_page,
		FRIENDS_TOTAL_PAGES_KEY: cache.friends_total_pages,
		FRIENDS_TOTAL_ELEMENTS_KEY: cache.friends_total_elements,
		PENDING_KEY: pending,
		SENT_KEY: sent,
	}


static func _is_supported_schema(value) -> bool:
	if not _is_number(value):
		return false
	return int(value) == SCHEMA_VERSION


static func _decode_profile(value, cache: InitialDataCache) -> bool:
	if value == null:
		return true
	if not value is Dictionary:
		return false
	var profile: Dictionary = value
	if not _has_valid_user_fields(profile):
		return false
	cache.user = User.from_dictionary(profile)
	cache.has_profile = true
	return true


static func _decode_offers(value, cache: InitialDataCache) -> bool:
	if value == null:
		return true
	if not value is Array:
		return false
	var offers: Array = []
	for item_variant in value:
		if not item_variant is Dictionary:
			return false
		var offer := ShopOffer.from_dictionary(item_variant)
		if offer == null or offer.offer_id.is_empty():
			return false
		offers.append(offer)
	cache.offers = offers
	cache.has_shop = true
	return true


static func _decode_inventory(value, cache: InitialDataCache) -> bool:
	if value == null:
		return true
	if not value is Array:
		return false
	var items: Array = []
	for item_variant in value:
		if not item_variant is Dictionary:
			return false
		var item := InventoryItem.from_dictionary(item_variant)
		if item == null or item.item_id.is_empty():
			return false
		items.append(item)
	cache.inventory = items
	cache.has_inventory = true
	return true


static func _decode_friends(value, cache: InitialDataCache) -> bool:
	if value == null:
		return true
	if not value is Dictionary:
		return false
	var data: Dictionary = value
	for key in [FRIENDS_KEY, PENDING_KEY, SENT_KEY]:
		if not data.has(key) or not data[key] is Array:
			return false
	for key in [FRIENDS_PAGE_KEY, FRIENDS_TOTAL_PAGES_KEY, FRIENDS_TOTAL_ELEMENTS_KEY]:
		if not data.has(key) or not _is_number(data[key]):
			return false
	var friends := _decode_friendships(data[FRIENDS_KEY])
	if friends.is_empty() and not (data[FRIENDS_KEY] as Array).is_empty():
		return false
	var pending := _decode_friendships(data[PENDING_KEY])
	if pending.is_empty() and not (data[PENDING_KEY] as Array).is_empty():
		return false
	var sent := _decode_friendships(data[SENT_KEY])
	if sent.is_empty() and not (data[SENT_KEY] as Array).is_empty():
		return false
	cache.friends = friends
	cache.pending = pending
	cache.sent = sent
	cache.friends_page = int(data[FRIENDS_PAGE_KEY])
	cache.friends_total_pages = int(data[FRIENDS_TOTAL_PAGES_KEY])
	cache.friends_total_elements = int(data[FRIENDS_TOTAL_ELEMENTS_KEY])
	cache.has_friends = true
	return true


static func _decode_friendships(value: Array) -> Array:
	var result: Array = []
	for item_variant in value:
		if not item_variant is Dictionary:
			return []
		var friendship := FriendMapper.from_dictionary(item_variant)
		if friendship == null:
			return []
		result.append(friendship)
	return result


static func _has_valid_user_fields(profile: Dictionary) -> bool:
	for key in ["id", "nickname", "equipped_avatar", "equipped_frame", "equipped_banner"]:
		if typeof(profile.get(key)) != TYPE_STRING:
			return false
	for key in ["level", "experience", "coins", "gems", "total_wins", "win_streak", "total_matches", "ranking_points"]:
		if not _is_number(profile.get(key)):
			return false
	if typeof(profile.get("has_banner")) != TYPE_BOOL:
		return false
	return true


static func _is_number(value) -> bool:
	var value_type := typeof(value)
	return value_type == TYPE_INT or value_type == TYPE_FLOAT
