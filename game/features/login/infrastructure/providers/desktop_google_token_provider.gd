extends GoogleTokenProvider
class_name DesktopGoogleTokenProvider
## Fluxo OAuth 2.0 "installed app" com redirect loopback para desktop:
## abre o navegador padrão em accounts.google.com (response_type=code +
## PKCE S256), recebe o authorization code em um listener HTTP local em
## 127.0.0.1 e o troca por tokens em https://oauth2.googleapis.com/token.
## O id_token retornado é o que POST /user/auth/google consome.
##
## Requer que o GOOGLE_CLIENT_ID seja de um cliente OAuth do tipo
## "Desktop app" no Google Cloud Console (audience idêntica à da API).
## Usa apenas classes builtin do Godot (TCPServer/StreamPeerTCP/HTTPRequest/
## Crypto/HashingContext) para não depender de servidor HTTP de engine ou
## de código nativo — funciona no editor e em builds desktop exportadas.
##
## Teste rápido (produção real exige o client_id desktop): abrir o jogo,
## clicar em GOOGLE e concluir o login no navegador padrão.

const AUTH_URL := "https://accounts.google.com/o/oauth2/v2/auth"
const TOKEN_URL := "https://oauth2.googleapis.com/token"
const LOOPBACK_HOST := "127.0.0.1"
const CALLBACK_PATH := "/callback"
const TIMEOUT_SECONDS := 180.0

var _http: HTTPRequest = null
var _server: TCPServer = null
var _peer: StreamPeerTCP = null
var _port: int = 0
var _state: String = ""
var _code_verifier: String = ""
var _started_at: float = 0.0


func _init() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 20.0


func get_id_token() -> String:
	_port = _find_free_port()
	if _port <= 0:
		AppLogger.debug("[Google] Sem porta loopback livre para o callback OAuth.")
		return ""

	_state = _random_token(32)
	_code_verifier = _random_token(64)
	_started_at = Time.get_ticks_msec() / 1000.0

	if not _listen():
		last_error = "Não foi possível iniciar o login com Google."
		return ""

	var redirect_uri := "http://%s:%d%s" % [LOOPBACK_HOST, _port, CALLBACK_PATH]
	var auth_url := _build_auth_url(redirect_uri)
	AppLogger.debug("[Google] Abrindo navegador para login (loopback :%d)..." % _port)
	if OS.shell_open(auth_url) != OK:
		_cleanup()
		return ""

	var code := await _wait_for_code(redirect_uri)
	if code.is_empty():
		last_error = "Login com Google cancelado."
		_cleanup()
		return ""

	var id_token := await _exchange_code_for_id_token(code, redirect_uri)
	if id_token.is_empty():
		last_error = "Não foi possível entrar com o Google. Tente novamente."
	_cleanup()
	return id_token


func _exchange_code_for_id_token(code: String, redirect_uri: String) -> String:
	var body := "code=%s&client_id=%s&redirect_uri=%s&grant_type=authorization_code&code_verifier=%s" % [
		code.uri_encode(),
		GlobalEnvironment.GOOGLE_CLIENT_ID.uri_encode(),
		redirect_uri.uri_encode(),
		_code_verifier.uri_encode(),
	]

	if _http.get_parent() == null:
		# HTTPRequest precisa estar dentro da árvore para processar.
		var tree := Engine.get_main_loop() as SceneTree
		if tree != null and tree.current_scene != null:
			tree.current_scene.add_child(_http)

	AppLogger.debug("[Google] Trocando code por tokens em %s ..." % TOKEN_URL)
	var err: Error = _http.request(
		TOKEN_URL,
		["Content-Type: application/x-www-form-urlencoded"],
		HTTPClient.METHOD_POST,
		body
	)
	if err != OK:
		AppLogger.debug("[Google] Falha ao iniciar troca de code (%s)." % error_string(err))
		return ""

	var result: Array = await _http.request_completed
	var response_code: int = result[1]
	var raw_body: PackedByteArray = result[3]
	var text := raw_body.get_string_from_utf8()
	AppLogger.debug("[Google] Token endpoint respondeu %d." % response_code)
	if response_code < 200 or response_code >= 300:
		AppLogger.debug("[Google] Token endpoint recusou: %s" % text.left(300))
		return ""

	var json := JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		AppLogger.debug("[Google] Resposta do token endpoint inválida.")
		return ""

	var data: Dictionary = json.data
	return str(data.get("id_token", ""))


func _build_auth_url(redirect_uri: String) -> String:
	var params := {
		"client_id": GlobalEnvironment.GOOGLE_CLIENT_ID,
		"redirect_uri": redirect_uri,
		"response_type": "code",
		"scope": "openid email profile",
		"state": _state,
		"code_challenge": _code_challenge(),
		"code_challenge_method": "S256",
		"prompt": "select_account",
	}
	var query := ""
	var first := true
	for key in params.keys():
		if not first:
			query += "&"
		query += "%s=%s" % [key, str(params[key]).uri_encode()]
		first = false
	return "%s?%s" % [AUTH_URL, query]


func _code_challenge() -> String:
	var hash := _sha256_bytes(_code_verifier.to_utf8_buffer())
	return _base64url(hash)


func _wait_for_code(_redirect_uri: String) -> String:
	# Aceita conexões até o timeout; responde ao navegador e encerra.
	while (Time.get_ticks_msec() / 1000.0) - _started_at < TIMEOUT_SECONDS:
		if _server != null and _server.is_connection_available():
			var peer := _server.take_connection()
			peer.poll()
			if peer.get_status() == StreamPeerTCP.STATUS_CONNECTED:
				_peer = peer
				break
		await _idle_frame()

	if _peer == null:
		AppLogger.debug("[Google] Nenhum callback recebido (timeout/cancelado).")
		return ""

	var request_line := ""
	var deadline := _started_at + TIMEOUT_SECONDS
	while (Time.get_ticks_msec() / 1000.0) < deadline:
		_peer.poll()
		var available := _peer.get_available_bytes()
		if available > 0:
			var data := _peer.get_data(available)
			request_line = data[1].get_string_from_utf8()
			break
		await _idle_frame()

	var code := _parse_callback_code(request_line)
	_respond_html(not code.is_empty())
	return code


func _parse_callback_code(request_line: String) -> String:
	# Linha de requisição: "GET /callback?code=...&state=... HTTP/1.1"
	var first_line := request_line.get_slice("\n", 0).strip_edges()
	var target := first_line.get_slice(" ", 1)
	if not target.begins_with(CALLBACK_PATH):
		return ""

	var query_string := ""
	var q := target.find("?")
	if q >= 0:
		query_string = target.substr(q + 1)

	var params := {}
	for pair in query_string.split("&"):
		if pair.is_empty():
			continue
		var kv := pair.split("=", true, 1)
		var key := kv[0].uri_decode()
		var value := kv[1].uri_decode() if kv.size() > 1 else ""
		params[key] = value

	if str(params.get("state", "")) != _state:
		AppLogger.debug("[Google] state do callback não confere.")
		return ""

	if params.has("error"):
		AppLogger.debug("[Google] Google recusou: %s" % str(params["error"]))
		return ""

	return str(params.get("code", ""))


func _respond_html(ok: bool) -> void:
	if _peer == null:
		return
	var title := "Login concluído" if ok else "Login cancelado"
	var message := (
		"Pode fechar esta aba e voltar ao jogo."
		if ok else
		"O login foi cancelado. Volte ao jogo e tente novamente."
	)
	var body := "<!doctype html><html lang=\"pt-BR\"><head><meta charset=\"utf-8\">" \
		+ "<title>%s — Letra a Letra</title></head><body style=\"font-family:sans-serif\">" % title \
		+ "<h1>%s</h1><p>%s</p></body></html>" % [title, message]
	var response := "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\n" \
		+ "Content-Length: %d\r\nConnection: close\r\n\r\n%s" % [body.to_utf8_buffer().size(), body]
	_peer.put_data(response.to_utf8_buffer())
	_peer.disconnect_from_host()


func _listen() -> bool:
	_server = TCPServer.new()
	var err := _server.listen(_port, LOOPBACK_HOST)
	if err != OK:
		AppLogger.debug("[Google] Não foi possível escutar em %s:%d (%s)." % [LOOPBACK_HOST, _port, error_string(err)])
		_server = null
		return false
	return true


func _find_free_port() -> int:
	# Porta efêmera do SO: escuta na 0, lê a porta atribuída e libera.
	var probe := TCPServer.new()
	var err := probe.listen(0, LOOPBACK_HOST)
	if err != OK:
		return -1
	var port := probe.get_local_port()
	probe.stop()
	return port


func _cleanup() -> void:
	if _server != null:
		_server.stop()
		_server = null
	if _peer != null:
		_peer.disconnect_from_host()
		_peer = null


func _idle_frame() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		await tree.process_frame


func _random_token(byte_count: int) -> String:
	var crypto := Crypto.new()
	return crypto.generate_random_bytes(byte_count).hex_encode()


func _sha256_bytes(data: PackedByteArray) -> PackedByteArray:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(data)
	return ctx.finish()


func _base64url(data: PackedByteArray) -> String:
	# RFC 4648 §5: base64url sem padding, como o PKCE exige.
	return Marshalls.raw_to_base64(data).replace("+", "-").replace("/", "_").rstrip("=")
