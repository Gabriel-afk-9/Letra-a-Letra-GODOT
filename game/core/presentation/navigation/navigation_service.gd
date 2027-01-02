extends RefCounted
class_name NavigationService

func go_to(scene: String) -> void:
	# Toda navegação com destino à Shell passa antes pela Loading,
	# que pré-carrega os dados iniciais (loja, inventário, perfil,
	# amigos) antes de liberar a renderização da Shell.
	if scene == AppRoutes.SHELL:
		_change_scene(AppRoutes.LOADING)
		return
	_change_scene(scene)

func go_to_shell() -> void:
	# Acesso direto à Shell, sem passar pela Loading. Usado pela
	# LoadingViewModel após concluir o pré-carregamento e pela
	# entrada OFFLINE (sem token, a Loading não teria o que carregar).
	_change_scene(AppRoutes.SHELL)

func quit_game() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	tree.quit()

# Apresenta uma cena já instanciada e configurada (preparada durante o
# handshake), sem remontá-la: a cena atual é trocada pela pré-construída
# e a transição é imediata. Usado somente pelo fluxo de preparação de
# partida; todo o restante do jogo continua usando go_to().
func present_prebuilt(scene_node: Node) -> void:
	if scene_node == null or not is_instance_valid(scene_node):
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var current: Node = tree.current_scene
	if current == scene_node:
		return
	# A cena preparada é filha da raiz (fora da cena atual) para sobreviver
	# ao change_scene; desparenta antes da troca para não ser liberada junto.
	# O desparentamento dispara o _exit_tree do nó: a cena marca a
	# apresentação para esse _exit_tree temporário não cancelar a partida.
	if scene_node.has_method("mark_presenting_prebuilt"):
		scene_node.call("mark_presenting_prebuilt")
	if scene_node.get_parent() == tree.root:
		tree.root.remove_child(scene_node)
	tree.change_scene_to_node(scene_node)

func _change_scene(scene: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	tree.call_deferred("change_scene_to_file", scene)
