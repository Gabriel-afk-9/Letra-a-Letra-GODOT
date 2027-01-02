extends WebSocketClient
class_name FakeWebSocketClient

var sent_messages: Array = []
var force_connected: bool = true

func _init() -> void:
	# provider dummy — não usado nos testes de buffering
	super._init(preload("res://tests/helpers/fake_auth_provider.gd").new())

func emit_message_dict(dict: Dictionary) -> void:
	message_received.emit(WebSocketMessage.from_dictionary(dict))


func is_socket_connected() -> bool:
	return force_connected


func send(payload: Dictionary) -> void:
	sent_messages.append(payload.duplicate())


func count_sent(type_value: String) -> int:
	var total := 0
	for payload_variant in sent_messages:
		if payload_variant is Dictionary and str(payload_variant.get("type", "")) == type_value:
			total += 1
	return total
