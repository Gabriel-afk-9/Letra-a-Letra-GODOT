extends RefCounted
class_name StagedCosmetics


static func stage(_staged: Array, asset_path: String, color: Color = Color.GREEN) -> Texture2D:
	var user_p := EquippableAssetPaths.user_path(asset_path)
	if user_p.is_empty():
		return null
	DirAccess.make_dir_recursive_absolute(EquippableAssetPaths.user_dir(asset_path))
	var image := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	image.fill(color)
	var err := OK
	if user_p.get_extension().to_lower() == "webp":
		err = image.save_webp(user_p, true)
	else:
		err = image.save_png(user_p)
	if err != OK:
		return null
	_staged.append(user_p)
	return EquippableAssetPaths.load_local_texture(asset_path)


static func stage_png(_staged: Array, asset_path: String, color: Color = Color.GREEN) -> Texture2D:
	return stage(_staged, asset_path, color)


static func clear(_staged: Array) -> void:
	for path in _staged:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	_staged.clear()
