extends RefCounted
class_name GoogleLoginUseCase
## Login com Google: pede o ID token ao provedor da plataforma, troca-o
## por uma sessão na API (POST /user/auth/google) e estabelece a sessão
## local via EstablishSessionUseCase. Token vazio (cancelamento/falha do
## provedor) vira erro amigável sem tocar na rede.


var _token_provider: GoogleTokenProvider
var _login_repository: LoginRepository
var _establish_session: EstablishSessionUseCase


func _init(
	token_provider: GoogleTokenProvider,
	login_repository: LoginRepository,
	establish_session: EstablishSessionUseCase
) -> void:
	_token_provider = token_provider
	_login_repository = login_repository
	_establish_session = establish_session


func execute() -> LoginResult:
	AppLogger.debug("[Google] Solicitando ID token ao provedor...")
	var id_token: String = await _token_provider.get_id_token()
	if id_token.strip_edges().is_empty():
		# Provider falhou/cancelou: preferir o motivo concreto dele (erro de
		# plugin/configuração) ao genérico, para a falha não sumir em silêncio.
		var provider_error := _token_provider.last_error.strip_edges()
		var message := provider_error if not provider_error.is_empty() else "Login com Google cancelado."
		# debug (não error): cancelamento do usuário é caminho esperado, não
		# falha; push_error tornaria o teste GUT tratar como erro inesperado.
		AppLogger.debug("[Google] Provedor não devolveu token: %s" % message)
		return LoginResult.new(false, null, "", message)

	AppLogger.info("[Google] ID token recebido (len=%d); trocando por sessão na API..." % id_token.length())
	var result: LoginResult = await _login_repository.google_login(id_token)
	AppLogger.info("[Google] Resposta da API: success=%s mensagem=\"%s\"" % [str(result.success), result.message])
	return await _establish_session.execute(result)
