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


func logout() -> bool:
	var response: HttpResponse = await _http_client.http_post(
		"/user/auth/logout",
		{}
	)
	return response.success
