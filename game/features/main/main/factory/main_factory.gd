extends RefCounted
class_name MainFactory

static func create() -> MainViewModel:
	var services := ServiceRegistry

	var login_repository := RemoteLoginRepository.new(services.http_client())

	var refresh_usecase := RefreshSessionUseCase.new(
		login_repository,
		services.user_repository(),
		SessionStore,
		services.session_persistence()
	)

	var establish_session := EstablishSessionUseCase.new(
		services.user_repository(),
		SessionStore,
		services.session_persistence()
	)

	var google_usecase := GoogleLoginUseCase.new(
		_create_google_token_provider(),
		login_repository,
		establish_session
	)

	var guest_usecase := GuestLoginUseCase.new(login_repository, establish_session)

	return MainViewModel.new(
		services.navigation_service(),
		refresh_usecase,
		SessionStore,
		services.session_persistence(),
		google_usecase,
		guest_usecase
	)


# Token do Google por plataforma: Android usa o plugin nativo (Credential
# Manager); desktop usa o fluxo loopback no navegador padrão.
static func _create_google_token_provider() -> GoogleTokenProvider:
	if OS.get_name() == "Android":
		return AndroidGoogleTokenProvider.new()
	return DesktopGoogleTokenProvider.new()
