extends GutTest

# Estado ONLINE/OFFLINE centralizado no SessionStore (autoload).


func before_each() -> void:
	SessionStore.end_session()
	SessionStore.set_online(false)


func after_each() -> void:
	SessionStore.end_session()


func _make_user() -> User:
	return User.new("u-1", "jogador@lal.gg", "Nick")


func test_session_starts_offline() -> void:
	assert_false(SessionStore.is_online(), "sem sessão validada = OFFLINE")


func test_set_online_toggles_state() -> void:
	SessionStore.set_online(true)
	assert_true(SessionStore.is_online())

	SessionStore.set_online(false)
	assert_false(SessionStore.is_online())


func test_start_session_does_not_mark_online() -> void:
	# Proteção do restore local: start_session também é chamado pelo
	# SessionPersistence.restore, que não valida nada com o servidor.
	SessionStore.start_session(_make_user(), "access", "refresh")

	assert_false(SessionStore.is_online(), "restore não pode virar ONLINE sozinho")


func test_end_session_forces_offline() -> void:
	SessionStore.start_session(_make_user(), "access")
	SessionStore.set_online(true)

	SessionStore.end_session()

	assert_false(SessionStore.is_online(), "fim de sessão zera para OFFLINE")
	assert_false(SessionStore.is_authenticated())
