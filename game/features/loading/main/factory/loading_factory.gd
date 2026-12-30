extends RefCounted
class_name LoadingFactory

static func create() -> LoadingViewModel:
	var services := ServiceRegistry

	var usecase := LoadInitialDataUseCase.new(
		services.user_repository(),
		RemoteShopRepository.new(services.http_client()),
		RemoteInventoryRepository.new(services.http_client()),
		RemoteFriendRepository.new(services.http_client()),
		SessionStore,
		services.initial_data_store(),
		RemoteLoginRepository.new(services.http_client()),
		services.session_persistence(),
		HydrateInitialDataUseCase.new(
			services.initial_data_cache_repository(),
			services.initial_data_store(),
			SessionStore
		),
		CacheInitialDataUseCase.new(
			services.initial_data_cache_repository(),
			services.initial_data_store(),
			SessionStore
		)
	)

	return LoadingViewModel.new(
		usecase,
		services.navigation_service(),
		SessionStore,
		services.initial_data_store(),
		services.session_persistence(),
		services.initial_data_cache_repository()
	)
