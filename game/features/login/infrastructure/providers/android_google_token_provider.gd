extends GoogleTokenProvider
class_name AndroidGoogleTokenProvider
## Obtém o ID token do Google no APK Android via o singleton do plugin
## GodotGoogleSignIn (Credential Manager — fluxo nativo recomendado).
##
## Plugin esperado: https://github.com/NiqueWrld/GodotGoogleSignIn
## (singleton "GodotGoogleSignIn", sinais sign_in_success(id_token, ...) e
## sign_in_failed(error), métodos initialize(client_id) e
## signInWithGoogleButton()). Requer export com Gradle Build.
##
## RESILIÊNCIA: o Android pausa/para o processo do Godot enquanto a folha de
## contas do sistema está na frente; a Activity pode ser recriada/desmontada
## e a cadeia de awaits (viewmodel → usecase → este provider, um RefCounted)
## pode ser liberada no meio — perdendo o await sem produzir erro nenhum
## (sintoma: volta à tela de login, botões livres, nenhuma mensagem).
## Para não depender de uma única cadeia frágil:
##  1. O sinal do plugin é conectado UMA vez, de forma lazy, e grava o
##     resultado em estado ESTÁTICO (_pending_token/_pending_error);
##  2. get_id_token() faz polling desse estado com timeout — se a instância
##     original morreu, qualquer instância nova enxerga o resultado;
##  3. Ao entrar, retoma um resultado pendente de uma sessão anterior
##     (o token é consumido uma única vez).
## Fora do Android (editor desktop) ou sem o plugin registrado, resolve ""
## imediatamente — quem chama traduz isso em erro amigável ao usuário.
## Falha real do plugin (não cancelamento) é guardada em last_error e
## logada com o texto bruto vindo do Credential Manager para diagnóstico.

const TIMEOUT_SECONDS := 180.0
const POLL_INTERVAL_SECONDS := 0.25

# Estado compartilhado entre instâncias: sobrevive à recriação do provider
# quando a Activity do Godot é remontada com a folha do Google aberta.
static var _pending_token: String = ""
static var _pending_error: String = ""
static var _has_pending_result: bool = false
static var _signal_connected: bool = false

var _plugin: Object = null
var _in_flight: bool = false


func get_id_token() -> String:
	last_error = ""

	if OS.get_name() != "Android":
		return ""

	# Retomada: um login anterior (instância já liberada) deixou resultado.
	if _has_pending_result:
		return _take_pending_result()

	if _in_flight:
		last_error = "Login com Google já em andamento."
		return ""

	var plugin := _resolve_plugin()
	if plugin == null:
		AppLogger.error("[Google] Plugin GodotGoogleSignIn não disponível nesta build.")
		last_error = "Login com Google indisponível nesta build."
		return ""

	_plugin = plugin
	_in_flight = true
	_has_pending_result = false
	_pending_token = ""
	_pending_error = ""

	if not _ensure_signals_connected():
		last_error = "Login com Google indisponível nesta build."
		_in_flight = false
		_plugin = null
		return ""

	# serverClientId do Credential Manager: DEVE ser o Web Client ID; o aud
	# do ID token emitido é este valor e o backend o confere.
	_plugin.initialize(GlobalEnvironment.GOOGLE_CLIENT_ID)
	AppLogger.info("[Google] Plugin inicializado; abrindo seletor de contas...")
	_plugin.signInWithGoogleButton()

	var token := await _wait_for_result()
	AppLogger.info("[Google] Provider resolveu token (len=%d, erro=\"%s\")." % [token.length(), last_error])
	_in_flight = false
	_plugin = null
	return token


# Conecta os sinais do plugin uma única vez (lazy): chamáveis estáticos →
# o resultado vai para o estado estático, independente da instância viva.
func _ensure_signals_connected() -> bool:
	if _signal_connected:
		return true

	var plugin := _resolve_plugin()
	if plugin == null:
		return false

	if not plugin.has_signal("sign_in_success") or not plugin.has_signal("sign_in_failed"):
		AppLogger.error("[Google] Plugin sem os sinais esperados (sign_in_success/sign_in_failed). Build incompatível.")
		return false

	plugin.connect("sign_in_success", _on_sign_in_success_static)
	plugin.connect("sign_in_failed", _on_sign_in_failed_static)
	_signal_connected = true
	AppLogger.info("[Google] Sinais do plugin conectados.")
	return true


# Polling com timeout: imune a sinal perdido no await e à recriação da
# instância — quem acorda é quem estiver vivo quando o estado preencher.
func _wait_for_result() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var waited := 0.0
	while not _has_pending_result:
		if waited >= TIMEOUT_SECONDS:
			AppLogger.error("[Google] Timeout aguardando o seletor de contas (nenhum sinal do plugin em %.0fs)." % TIMEOUT_SECONDS)
			last_error = "O login com Google demorou demais. Tente novamente."
			_has_pending_result = true
			_pending_token = ""
			_pending_error = last_error
			break
		if tree != null:
			await tree.create_timer(POLL_INTERVAL_SECONDS).timeout
		else:
			await Engine.get_main_loop().create_timer(POLL_INTERVAL_SECONDS).timeout
		waited += POLL_INTERVAL_SECONDS
	return _take_pending_result()


func _take_pending_result() -> String:
	var token := _pending_token
	if _pending_error.strip_edges() != "":
		last_error = _pending_error
	_pending_token = ""
	_pending_error = ""
	_has_pending_result = false
	return token


func _resolve_plugin() -> Object:
	if Engine.has_singleton("GodotGoogleSignIn"):
		return Engine.get_singleton("GodotGoogleSignIn")
	return null


# Reinício de processo (app morto e reaberto): descarta qualquer resultado
# pendente e reconecta os sinais — estado estático não sobrevive ao restart,
# então isto é só um guard para o caso de hot-reload no editor.
static func reset_pending_state() -> void:
	_pending_token = ""
	_pending_error = ""
	_has_pending_result = false
	_signal_connected = false


static func _on_sign_in_success_static(id_token: String, email: String = "", _display_name: String = "") -> void:
	AppLogger.info("[Google] sign_in_success: email=%s token_len=%d" % [email, id_token.length()])
	_pending_token = id_token
	_pending_error = ""
	_has_pending_result = true


static func _on_sign_in_failed_static(error: String = "") -> void:
	# NÃO descartar o motivo: em diagnóstico ele distingue cancelamento do
	# usuário de erro de configuração (SHA-1/package/aud) rejeitado pelo
	# Credential Manager logo após a seleção da conta.
	AppLogger.error("[Google] sign_in_failed: %s" % error)
	_pending_token = ""
	_pending_error = _classify_failure(error)
	_has_pending_result = true


# Traduz a mensagem bruta do plugin/Credential Manager para algo acionável;
# o texto original fica no log (AppLogger.error acima) para conferência.
static func _classify_failure(error: String) -> String:
	var text := error.to_lower()
	if text.contains("cancel") or text.contains("no credential") or text.contains("user canceled") or text.contains("interrupted"):
		return "Login com Google cancelado."
	if text.contains("developer") or text.contains("configuration") or text.contains("signing") or text.contains("package") or text.contains("not initialized"):
		return "Configuração do login Google inválida. Contate o suporte."
	return "Não foi possível entrar com o Google. Tente novamente."
