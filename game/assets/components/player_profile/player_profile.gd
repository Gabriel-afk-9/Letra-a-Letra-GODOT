extends Control
class_name PlayerProfile

# Composição reutilizável de perfil cosmético: Banner como fundo,
# Avatar dentro da moldura (Frame) por cima.
#
# Uso único em todas as telas (Home, partida, matchmaking e lista de
# amigos) — nenhuma tela monta avatar/moldura por conta própria.
# Cada camada é independente: textura nula apenas esconde a camada,
# preservando exatamente o visual atual (sem moldura, fundo padrão).
#
# O tamanho é configurável pelo chamador via custom_minimum_size
# (ex.: 70x70 no card, 64x64/56x56 nas linhas de amigos). As texturas
# preenchem sem deformar (KEEP_ASPECT_COVERED) e nunca recebem clique
# (MOUSE_FILTER_IGNORE).

@onready var banner_rect: TextureRect = $BannerTexture
@onready var frame_box: PanelContainer = $FrameBox
@onready var avatar_rect: TextureRect = $FrameBox/AvatarTexture
@onready var frame_rect: TextureRect = $FrameBox/FrameTexture


func set_avatar_texture(tex: Texture2D) -> void:
	if is_instance_valid(avatar_rect):
		avatar_rect.texture = tex


func set_frame_texture(tex: Texture2D) -> void:
	if not is_instance_valid(frame_rect):
		return
	if tex != null:
		frame_rect.texture = tex
		frame_rect.visible = true
	else:
		frame_rect.visible = false


func set_banner_texture(tex: Texture2D) -> void:
	if not is_instance_valid(banner_rect):
		return
	if tex != null:
		banner_rect.texture = tex
		banner_rect.visible = true
	else:
		banner_rect.visible = false


# Aplica as três camadas de uma vez (qualquer uma pode ser nula).
func apply_profile(avatar_tex: Texture2D, frame_tex: Texture2D, banner_tex: Texture2D) -> void:
	set_avatar_texture(avatar_tex)
	set_frame_texture(frame_tex)
	set_banner_texture(banner_tex)


# Estilo da caixa do avatar (fundo/borda). Usado pelo PlayerCard para
# manter as cores por estado (local/oponente/buscando); nas linhas de
# amigos fica o estilo padrão definido no chamador.
# As content margins são zeradas numa cópia: elas inflariam o mínimo
# combinado do FrameBox e vazariam a moldura para fora da caixa.
func set_frame_stylebox(stylebox: StyleBox) -> void:
	if is_instance_valid(frame_box) and stylebox != null:
		var copy := stylebox.duplicate() as StyleBox
		if copy != null:
			copy.content_margin_left = 0.0
			copy.content_margin_top = 0.0
			copy.content_margin_right = 0.0
			copy.content_margin_bottom = 0.0
			frame_box.add_theme_stylebox_override("panel", copy)
		else:
			frame_box.add_theme_stylebox_override("panel", stylebox)


# Tamanho mínimo do quadrado do avatar (card normal/compacto).
# Mantém raiz, avatar e moldura sincronizados: se qualquer camada
# ficar com mínimo maior que a raiz, o FrameBox vaza para o canto.
func set_avatar_minimum_size(min_size: Vector2) -> void:
	custom_minimum_size = min_size
	if is_instance_valid(avatar_rect):
		avatar_rect.custom_minimum_size = min_size
	if is_instance_valid(frame_rect):
		frame_rect.custom_minimum_size = min_size
