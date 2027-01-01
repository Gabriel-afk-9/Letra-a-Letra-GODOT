extends BaseViewModel
class_name MainViewModel


var _navigation: NavigationService
var _refresh_usecase: RefreshSessionUseCase = null
var _google_usecase: GoogleLoginUseCase = null
var _guest_usecase: GuestLoginUseCase = null
var _session_store = null
var _persistence: SessionPersistence = null


func _init(
	navigation: NavigationService,
	refresh_usecase: RefreshSessionUseCase = null,
	session_store = null,
	persistence: SessionPersistence = null,
	google_usecase: GoogleLoginUseCase = null,
	guest_usecase: GuestLoginUseCase = null
) -> void:
	_navigation = navigation
	_refresh_usecase = refresh_usecase
	_session_store = session_store
	_persistence = persistence
	_google_usecase = google_usecase
	_guest_usecase = guest_usecase


func try_auto_login() -> bool:
	if _refresh_usecase == null or _session_store == null:
		return false
	if _persistence != null and not _session_store.is_authenticated():
		_persistence.restore(_session_store)
	if not _session_store.has_refresh_token():
		return false
	_set_loading(true)
	var result: LoginResult = await _refresh_usecase.execute()
	_set_loading(false)
	if not result.success:
		return false
	# Autenticação da entrada bem-sucedida (refresh + perfil) = ONLINE.
	# A recuperação OFFLINE → ONLINE enquanto já se está no jogo é
	# promovida apenas pela sincronização da Home, nunca aqui.
	if _session_store.has_method("set_online"):
		_session_store.set_online(true)
	_navigation.go_to(AppRoutes.LOADING)
	return true


# Guarda síncrona contra duplo-toque: login_with_google()/continue_as_guest()
# são async (o `await` do usecase suspende), então o segundo toque chegaria
# antes de is_loading() virar true na primeira chamada se a guarda dependesse
# só dele. O flag é marcado ANTES de qualquer await.
var _auth_in_flight: bool = false


func login_with_google() -> void:
	if _google_usecase == null:
		_set_error("Login com Google indisponível nesta build.")
		return
	if _auth_in_flight or is_loading():
		return

	_auth_in_flight = true
	_clear_error()
	_set_loading(true)
	var result: LoginResult = await _google_usecase.execute()
	_set_loading(false)
	_auth_in_flight = false

	if result.success:
		_navigation.go_to(AppRoutes.LOADING)
		return

	_set_error(result.message if not result.message.is_empty() else "Não foi possível entrar com o Google.")


func continue_as_guest() -> void:
	if _guest_usecase == null:
		_set_error("Entrada como convidado indisponível nesta build.")
		return
	if _auth_in_flight or is_loading():
		return

	_auth_in_flight = true
	_clear_error()
	_set_loading(true)
	var result: LoginResult = await _guest_usecase.execute()
	_set_loading(false)
	_auth_in_flight = false

	if result.success:
		_navigation.go_to(AppRoutes.LOADING)
		return

	_set_error(result.message if not result.message.is_empty() else "Não foi possível entrar como convidado.")
