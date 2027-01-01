extends RefCounted
class_name GoogleTokenResult


var success: bool
var id_token: String
var error_message: String


func _init(
	p_success: bool = false,
	p_id_token: String = "",
	p_error_message: String = ""
) -> void:
	success = p_success
	id_token = p_id_token
	error_message = p_error_message
