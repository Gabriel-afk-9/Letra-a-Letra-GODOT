extends RefCounted
class_name EstablishSessionUseCase
## Pós-login compartilhado: dado um LoginResult já autenticado pela API
## (email/senha, Google id_token ou convidado), carrega o perfil, abre a
## sessão ONLINE no SessionStore e persiste. Usado por todos os fluxos de
## entrada para não duplicar a sequência perfil → sessão → navegação.


var _user_repository: UserRepository
var _session_store
var _persistence: SessionPersistence = null


func _init(
	user_repository: UserRepository,
	session_store,
	persistence: SessionPersistence = null
) -> void:
	_user_repository = user_repository
	_session_store = session_store
	_persistence = persistence


func execute(result: LoginResult) -> LoginResult:
	if not result.success:
		return result

	AppLogger.debug("[Session] API autenticou; buscando perfil (access_token len=%d)..." % result.access_token.length())
	var user := await _user_repository.fetch_current_user(result.access_token)

	if user == null:
		AppLogger.error("[Session] Perfil não carregou após login; acesso descartado (access_token len=%d)." % result.access_token.length())
		return LoginResult.new(false, null, "", "Não foi possível carregar seu perfil. Tente novamente.")
	AppLogger.info("[Session] Perfil OK (%s); abrindo sessão..." % user.email)

	_session_store.start_session(user, result.access_token, result.refresh_token)
	if _session_store.has_method("set_online"):
		# Autenticação online bem-sucedida → sessão ONLINE (entrada).
		_session_store.set_online(true)
	if _persistence != null:
		_persistence.save(_session_store)

	return LoginResult.new(true, user, result.access_token, result.message, result.refresh_token)
