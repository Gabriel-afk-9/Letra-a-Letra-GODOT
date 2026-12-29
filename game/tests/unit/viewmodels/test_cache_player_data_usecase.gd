extends GutTest


class FakePlayerDataRepository:
	extends PlayerDataRepository
	var saved: Array = []
	var save_result := true

	func save(player_data: PlayerData) -> bool:
		if save_result:
			saved.append(player_data)
		return save_result


func _make_user(nickname: String = "Nick") -> User:
	return User.new("u-1", "jogador@lal.gg", nickname, 10, 67, 100, 5, 15, 2, 100, 42)


func test_execute_saves_valid_player_data() -> void:
	var repo := FakePlayerDataRepository.new()
	var usecase := CachePlayerDataUseCase.new(repo)

	var result := usecase.execute(_make_user())

	assert_true(result, "deve persistir dados válidos")
	assert_eq(repo.saved.size(), 1)
	var data: PlayerData = repo.saved[0]
	assert_eq(data.player_id, "u-1")
	assert_eq(data.nickname, "Nick")
	assert_eq(data.level, 10)
	assert_eq(data.coins, 100)
	assert_gt(data.updated_at, 0, "deve registrar o horário da persistência")


func test_execute_with_null_user_returns_false() -> void:
	var repo := FakePlayerDataRepository.new()
	var usecase := CachePlayerDataUseCase.new(repo)

	assert_false(usecase.execute(null))
	assert_eq(repo.saved.size(), 0, "não deve salvar nada para user nulo")


func test_execute_with_invalid_user_does_not_save() -> void:
	var repo := FakePlayerDataRepository.new()
	var usecase := CachePlayerDataUseCase.new(repo)

	assert_false(usecase.execute(_make_user("   ")))
	assert_eq(repo.saved.size(), 0, "nickname vazio invalida os dados")


func test_execute_returns_false_when_save_fails() -> void:
	var repo := FakePlayerDataRepository.new()
	repo.save_result = false
	var usecase := CachePlayerDataUseCase.new(repo)

	assert_false(usecase.execute(_make_user()))
	assert_eq(repo.saved.size(), 0)


func test_execute_without_repository_returns_false() -> void:
	var usecase := CachePlayerDataUseCase.new(null)

	assert_false(usecase.execute(_make_user()))
