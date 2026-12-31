extends RefCounted
class_name CosmeticAssets

# Camada centralizada de carregamento/cache/download dos cosméticos.
#
# Reutiliza o serviço de distribuição já existente
# (EquippableAssetService, exposto pelo ServiceRegistry como
# avatar_assets()): download seletivo da CDN para user://, cache em
# memória e leitura local user:// -> res://. Nenhum segundo mecanismo
# é criado; baixar é sempre opcional e por asset.
#
# Contrato de fallback (único lugar que decide):
# - sem assetPath equipado            -> null (visual atual intacto)
# - asset ainda não baixado / falha  -> null ou default da categoria
#   apenas para Avatar/Cell (comportamento atual preservado);
#   Banner/Frame/Board não têm default empacotado, então null mantém
#   exatamente o visual de hoje (sem moldura, botão/tabuleiro atuais).
# - EMOTE é reservado ao futuro (animação de vitória): aqui ele só
#   resolve caminho/cache/download; nenhuma reprodução é feita.

const CATEGORY_AVATAR := "AVATAR"
const CATEGORY_BANNER := "BANNER"
const CATEGORY_FRAME := "FRAME"
const CATEGORY_EMOTE := "EMOTE"
const CATEGORY_BOARD := "BOARD"
const CATEGORY_CELL := "CELL"

# Categorias com representação estática atual (textura). EMOTE fica
# fora de propósito: será animação reproduzida no fim da partida.


static func is_static_category(category: String) -> bool:
	match category.strip_edges().to_upper():
		CATEGORY_AVATAR, CATEGORY_BANNER, CATEGORY_FRAME, CATEGORY_BOARD, CATEGORY_CELL:
			return true
	return false


static func default_texture(category: String) -> Texture2D:
	var path := EquippableAssetPaths.default_res_path(category)
	if path.is_empty():
		return null
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


# Textura local do cosmético equipado, ou null quando não há o que
# mostrar (sem equipado, ainda não baixado ou falha de leitura).
# Não dispara download: quem quer baixar chama ensure_downloaded().
static func local_texture(asset_path: String) -> Texture2D:
	var clean := asset_path.strip_edges()
	if clean.is_empty():
		return null
	return EquippableAssetPaths.load_local_texture(clean)


# Textura exibível agora: local quando presente; senão o default
# empacotado da categoria (Avatar/Cell) ou null (Banner/Frame/Board).
static func texture_for(service: EquippableAssetService, asset_path: String, category_hint: String = "") -> Texture2D:
	var clean := asset_path.strip_edges()
	if clean.is_empty():
		return default_texture(category_hint)
	if service != null:
		var cached := service.texture_for(CosmeticCatalog.path_to_item(clean, category_hint))
		if cached != null:
			return cached
	var local := local_texture(clean)
	if local != null:
		return local
	var category := str(EquippableAssetPaths.parse(clean).get("category", "")).strip_edges().to_upper()
	if category.is_empty():
		category = category_hint.strip_edges().to_upper()
	return default_texture(category)


# Só o asset, sem default: null enquanto não estiver no dispositivo.
# Usado por Frame/Board, cuja ausência deve preservar o visual
# atual em vez de desenhar uma imagem substituta.
static func texture_if_present(asset_path: String) -> Texture2D:
	return local_texture(asset_path)


static func has_local(asset_path: String) -> bool:
	var clean := asset_path.strip_edges()
	if clean.is_empty():
		return false
	if not bool(EquippableAssetPaths.parse(clean).get("valid", false)):
		return false
	var user_p := EquippableAssetPaths.user_path(clean)
	if not user_p.is_empty() and FileAccess.file_exists(user_p):
		return true
	var res_p := EquippableAssetPaths.res_path(clean)
	if res_p.is_empty():
		return false
	if ResourceLoader.exists(res_p):
		return true
	return FileAccess.file_exists(res_p)


static func needs_download(service: EquippableAssetService, asset_path: String, category_hint: String = "") -> bool:
	if service == null:
		return false
	var clean := asset_path.strip_edges()
	if clean.is_empty() or has_local(clean):
		return false
	return service.needs_download(CosmeticCatalog.path_to_item(clean, category_hint))


static func is_downloading(service: EquippableAssetService, asset_path: String) -> bool:
	if service == null:
		return false
	var clean := asset_path.strip_edges()
	if clean.is_empty():
		return false
	return service.is_downloading(InventoryItem.new(clean, "", "EQUIPPABLE", "", "", 0, false, "", "", clean))


# Baixa sob demanda (seletivo): dispara o download do serviço atual
# quando o asset não está no dispositivo. Quem exibe deve reagir ao
# sinal asset_ready e reconstruir a textura pelo caminho.
static func ensure_downloaded(service: EquippableAssetService, asset_path: String, category_hint: String = "") -> void:
	if service == null:
		return
	var clean := asset_path.strip_edges()
	if clean.is_empty():
		return
	var item := CosmeticCatalog.path_to_item(clean, category_hint)
	if service.needs_download(item) and not service.is_downloading(item):
		service.download(item)


# Textura exibível de um dicionário de cosméticos equipados para a
# categoria pedida. None quando nada equipado (fallback do chamador),
# exceto Avatar/Cell, cujo default empacotado é mantido por padrão.
static func equipped_texture(service: EquippableAssetService, cosmetics: Array, category: String) -> Texture2D:
	var path := CosmeticCatalog.asset_path(cosmetics, category)
	if path.is_empty():
		if category.strip_edges().to_upper() in [CATEGORY_AVATAR, CATEGORY_CELL]:
			return default_texture(category)
		return null
	if category.strip_edges().to_upper() in [CATEGORY_AVATAR, CATEGORY_CELL]:
		return texture_for(service, path, category)
	if category.strip_edges().to_upper() == CATEGORY_EMOTE:
		return local_texture(path)
	return texture_if_present(path)
