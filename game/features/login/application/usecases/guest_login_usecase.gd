extends RefCounted
class_name GuestLoginUseCase
## Entrada como convidado: POST /user/auth/guest cria a conta convidada e
## já emite sessão; EstablishSessionUseCase completa perfil + persistência.
## Cada toque cria uma conta nova — o chamador deve guardar duplo-toque
## (loading no botão já cobre isso via MainViewModel).


var _login_repository: LoginRepository
var _establish_session: EstablishSessionUseCase


func _init(
	login_repository: LoginRepository,
	establish_session: EstablishSessionUseCase
) -> void:
	_login_repository = login_repository
	_establish_session = establish_session


func execute() -> LoginResult:
	var result: LoginResult = await _login_repository.guest_login()
	return await _establish_session.execute(result)
