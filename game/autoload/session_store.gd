extends Node

signal session_started(user: User)
signal session_ended
signal session_changed

var _current_user: User = null
var _access_token: String = ""
var _refresh_token: String = ""
var _current_game_id: String = ""

# Estado da sessão ONLINE/OFFLINE. Determinado na entrada (auth
# bem-sucedida = ONLINE) e promovido apenas por uma sincronização
# bem-sucedida na Home. Uma falha nunca rebaixa ONLINE → OFFLINE;
# a única baixa legítima é o fim da sessão (end_session).
var _online: bool = false


func start_session(user: User, access_token: String, refresh_token: String = "") -> void:
	_current_user = user
	_access_token = access_token
	if not refresh_token.is_empty():
		_refresh_token = refresh_token

	session_started.emit(user)
	session_changed.emit()


func set_tokens(access_token: String, refresh_token: String = "") -> void:
	_access_token = access_token
	if not refresh_token.is_empty():
		_refresh_token = refresh_token
	session_changed.emit()


func end_session() -> void:
	_clear_session()

	session_ended.emit()
	session_changed.emit()


func is_authenticated() -> bool:
	return _current_user != null and not _access_token.is_empty()


func has_user() -> bool:
	return _current_user != null


func has_token() -> bool:
	return not _access_token.is_empty()


func get_user() -> User:
	return _current_user


func get_token() -> String:
	return _access_token


func get_refresh_token() -> String:
	return _refresh_token


func has_refresh_token() -> bool:
	return not _refresh_token.is_empty()


func set_current_game_id(game_id: String) -> void:
	_current_game_id = game_id
	session_changed.emit()

func get_current_game_id() -> String:
	return _current_game_id

func clear_current_game_id() -> void:
	_current_game_id = ""
	session_changed.emit()

func _clear_session() -> void:
	_current_user = null
	_access_token = ""
	_refresh_token = ""
	_current_game_id = ""
	# Sem sessão não há como sustentar ONLINE; end_session é o único
	# caminho de baixa (logout/expiração), nunca uma falha de rede.
	_online = false

func has_session() -> bool:
	return has_user() and has_token()


func is_online() -> bool:
	return _online


func set_online(online: bool) -> void:
	_online = online
