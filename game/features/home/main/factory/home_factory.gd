extends RefCounted
class_name HomeFactory

static func create() -> HomeViewModel:
	var services := ServiceRegistry

	var get_current_user_usecase := GetCurrentUserUseCase.new(
		services.user_repository(),
		SessionStore
	)

	var login_repository := RemoteLoginRepository.new(
		services.http_client()
	)

	var refresh_session_usecase := RefreshSessionUseCase.new(
		login_repository,
		services.user_repository(),
		SessionStore,
		services.session_persistence()
	)

	var cache_player_data_usecase := CachePlayerDataUseCase.new(
		LocalPlayerDataRepository.new()
	)

	return HomeViewModel.new(
		get_current_user_usecase,
		services.navigation_service(),
		services.initial_data_store(),
		login_repository,
		SessionStore,
		services.session_persistence(),
		cache_player_data_usecase,
		refresh_session_usecase
	)
