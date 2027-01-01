extends GutTest

# Contrato HTTP do repositório remoto para os fluxos novos:
# - google_login: POST /user/auth/google {"token": id_token}
# - guest_login:  POST /user/auth/guest {} (201)
# Ambos parseiam o mesmo AuthUserResponse ({data:{token, refreshToken}})
# via LoginMapper, como o login por email.


func _body(token: String, refresh_token: String) -> Dictionary:
	return {
		"success": true,
		"message": "ok",
		"data": {"id": "u-1", "token": token, "refreshToken": refresh_token},
	}


func test_google_login_posts_id_token_to_google_endpoint() -> void:
	var http := FakeHttpClient.new(FakeAuthProvider.new())
	http.scripted_response = HttpResponse.new(200, true, _body("lal-access", "lal-refresh"), "")
	var repo := RemoteLoginRepository.new(http)

	var result: LoginResult = await repo.google_login("google.id.token")

	assert_eq(http.last_endpoint, "/user/auth/google")
	assert_eq(http.last_method, "POST")
	assert_eq(http.last_body, {"token": "google.id.token"})
	assert_true(result.success)
	assert_eq(result.access_token, "lal-access")
	assert_eq(result.refresh_token, "lal-refresh")


func test_guest_login_posts_empty_body_to_guest_endpoint() -> void:
	var http := FakeHttpClient.new(FakeAuthProvider.new())
	http.scripted_response = HttpResponse.new(201, true, _body("guest-access", "guest-refresh"), "")
	var repo := RemoteLoginRepository.new(http)

	var result: LoginResult = await repo.guest_login()

	assert_eq(http.last_endpoint, "/user/auth/guest")
	assert_eq(http.last_method, "POST")
	assert_true(http.last_body.is_empty())
	assert_true(result.success)
	assert_eq(result.access_token, "guest-access")
	assert_eq(result.refresh_token, "guest-refresh")


func test_google_login_401_keeps_api_message_and_is_not_connection_error() -> void:
	var http := FakeHttpClient.new(FakeAuthProvider.new())
	http.scripted_response = HttpResponse.new(401, false, {"success": false, "code": "INVALID_TOKEN", "message": "Token inválido."}, "Token inválido.")
	var repo := RemoteLoginRepository.new(http)

	var result: LoginResult = await repo.google_login("token-ruim")

	assert_eq(http.last_endpoint, "/user/auth/google")
	assert_false(result.success)
	assert_false(result.connection_error, "4xx é rejeição, não falha de conexão")
	assert_eq(result.message, "Token inválido.")


func test_guest_login_no_response_is_connection_error() -> void:
	var http := FakeHttpClient.new(FakeAuthProvider.new())
	http.scripted_response = HttpResponse.new(0, false, {}, "")
	var repo := RemoteLoginRepository.new(http)

	var result: LoginResult = await repo.guest_login()

	assert_false(result.success)
	assert_true(result.connection_error, "sem resposta (status 0) = falha de conexão")
