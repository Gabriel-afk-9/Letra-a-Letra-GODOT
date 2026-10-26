extends RefCounted
class_name LoginResult


var success: bool

var user: User

var access_token: String

var refresh_token: String

var message: String

# true quando a falha veio de conexão (sem resposta, timeout) ou da
# API indisponível (5xx) — nunca por credenciais rejeitadas (4xx).
# É o único gatilho que permite a entrada OFFLINE com playerData local.
var connection_error: bool


func _init(
	p_success: bool = false,
	p_user: User = null,
	p_access_token: String = "",
	p_message: String = "",
	p_refresh_token: String = "",
	p_connection_error: bool = false
) -> void:

	success = p_success
	user = p_user
	access_token = p_access_token
	message = p_message
	refresh_token = p_refresh_token
	connection_error = p_connection_error
