extends GoogleTokenProvider
class_name FakeGoogleTokenProvider

# Provider fake para testes: devolve um token scriptado sem abrir navegador
# nem tocar no plugin Android. Token vazio simula cancelamento do usuário.

var scripted_token: String = ""
var scripted_error: String = ""
var get_id_token_calls: int = 0
# true: get_id_token suspende até o próximo frame, simulando o tempo real
# do seletor de contas/navegador (necessário para testar guarda de
# duplo-toque, que depende do primeiro await ainda estar pendente).
var suspend_until_frame: bool = false

signal _released


func get_id_token() -> String:
	get_id_token_calls += 1
	last_error = scripted_error
	if suspend_until_frame:
		var tree := Engine.get_main_loop() as SceneTree
		if tree != null:
			await tree.process_frame
		_released.emit()
	return scripted_token
