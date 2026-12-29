extends BaseViewModel

class_name LoginViewModel


var _usecase: LoginUseCase
var _navigation: NavigationService
var _enter_offline_usecase: EnterOfflineSessionUseCase = null


func _init(
	usecase: LoginUseCase,
	navigation: NavigationService,
	enter_offline_usecase: EnterOfflineSessionUseCase = null
) -> void:

	_usecase = usecase
	_navigation = navigation
	_enter_offline_usecase = enter_offline_usecase


func login(
	email: String,
	password: String
) -> void:

	_clear_error()

	_set_loading(true)

	var result: LoginResult = await _usecase.execute(
		email,
		password
	)

	_set_loading(false)

	if result.success:

		_navigation.go_to(AppRoutes.LOADING)
		return

	# Somente falha de conexão (API não respondeu) com playerData
	# local disponível permite a entrada OFFLINE. Credenciais
	# rejeitadas (4xx) caem no erro normal e permanecem aqui.
	if result.connection_error and _try_enter_offline():
		return

	_set_error(result.message)


func _try_enter_offline() -> bool:
	if _enter_offline_usecase == null:
		return false
	var offline_user: User = _enter_offline_usecase.execute()
	if offline_user == null:
		return false
	# Acesso direto à Shell: sem token não há como a Loading pré-
	# carregar dados da API; a Home exibe o playerData local.
	_navigation.go_to_shell()
	return true


func go_to_register() -> void:
	_navigation.go_to(AppRoutes.REGISTER)
