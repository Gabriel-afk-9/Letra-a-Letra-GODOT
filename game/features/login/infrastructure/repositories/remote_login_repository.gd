extends LoginRepository
class_name RemoteLoginRepository

var _http_client: HttpClient

func _init(http_client: HttpClient) -> void:
	_http_client = http_client

func login(request: LoginRequest) -> LoginResult:
	var response: HttpResponse = await _http_client.http_post(
		"/user/auth",
		request.to_dictionary()
	)
	if not response.success:
		return LoginResult.new(
			false, null, "", response.error_message, "",
			_is_connection_failure(response)
		)
	return LoginMapper.from_response_body(response.body)


func google_login(id_token: String) -> LoginResult:
	# Contrato da API (GoogleAuthRequest): POST /user/auth/google {"token": <ID token>}.
	# A resposta é o mesmo AuthUserResponse do login por email
	# ({id, token, refreshToken}), então o LoginMapper existente a cobre.
	AppLogger.debug("[Google] POST /user/auth/google (token len=%d)..." % id_token.length())
	var response: HttpResponse = await _http_client.http_post(
		"/user/auth/google",
		{"token": id_token}
	)
	# status 400 aqui = token rejeitado na verificação do Google (assinatura/
	# aud/exp); o corpo traz code+message que o _friendly_auth_error repassa.
	AppLogger.info("[Google] POST /user/auth/google -> status=%d success=%s erro=\"%s\"" % [response.status_code, str(response.success), response.error_message])
	if not response.success:
		return LoginResult.new(
			false, null, "", _friendly_auth_error(response), "",
			_is_connection_failure(response)
		)
	return LoginMapper.from_response_body(response.body)


func guest_login() -> LoginResult:
	# POST /user/auth/guest (sem corpo): cria uma conta convidada nova a
	# cada chamada e já emite a sessão ({token, refreshToken}, 201).
	var response: HttpResponse = await _http_client.http_post(
		"/user/auth/guest",
		{}
	)
	if not response.success:
		return LoginResult.new(
			false, null, "", _friendly_auth_error(response), "",
			_is_connection_failure(response)
		)
	return LoginMapper.from_response_body(response.body)


func refresh(refresh_token: String) -> LoginResult:
	var response: HttpResponse = await _http_client.http_post(
		"/user/auth/refresh",
		{"refreshToken": refresh_token}
	)
	if not response.success:
		return LoginResult.new(
			false, null, "", response.error_message, "",
			_is_connection_failure(response)
		)
	return LoginMapper.from_response_body(response.body)


# Status 0 = requisição sem resposta (sem conexão/timeout); 5xx = API
# indisponível. São as únicas falhas que habilitam a entrada OFFLINE.
# 4xx (ex.: credenciais inválidas) é rejeição do servidor, não conexão.
func _is_connection_failure(response: HttpResponse) -> bool:
	return response.status_code == 0 or response.is_server_error()


# Tradução PT-BR dos erros da API para os fluxos Google/convidado. O corpo
# de erro traz {success:false, code, message}; sem code legível, cai na
# mensagem genérica já usada pelo login por email.
func _friendly_auth_error(response: HttpResponse) -> String:
	if response.error_message.is_empty():
		return "Erro ao autenticar. Tente novamente."
	return response.error_message


func logout() -> bool:
	var response: HttpResponse = await _http_client.http_post(
		"/user/auth/logout",
		{}
	)
	return response.success
