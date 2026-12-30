# AGENTS.md

## Project

- Godot 4.8 client (GDScript) for "Letra a Letra", a multiplayer word-hunt game. Backend: external Spring Boot API ([Letra-a-Letra-API](https://github.com/Zidan-09/Letra-a-Letra-API)).
- **The Godot project root is `game/`** — open `game/project.godot` in the editor, not the repo root.
- Tests: GUT 9.7.1 `game/addons/gut` — 467 tests 3078 asserts ~5s `godot --headless --path game -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -ginclude_subdirs -gprefix=test_ -gexit` (ou `Project > Tools > GUT > Run All`; Steam sem PATH use caminho completo `C:\Program Files (x86)\Steam\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe`). GDScript errors also surface via `F5` at runtime.
- No linters, no CI, no package manager.
- URLs are hardcoded in `game/core/infrastructure/environment/global_environment.gd`: `API_BASE_URL = "https://api.letraaletradev.qzz.io"`, `WS_BASE_URL = "wss://api.letraaletradev.qzz.io/ws/game"` (sem prefixo `/api` — o Spring está no root path neste host). Without a reachable backend, login/matchmaking fail.
- Code comments and user-facing strings are PT-BR; identifiers are English. Keep this convention.

## Architecture

Clean Architecture, feature-first. Every feature under `game/features/<name>/` has this exact layout:

```
main/factory/            # static Factory.create() -> ViewModel, wires all dependencies
application/usecases/    # business logic
domain/                  # requests, results, models
infrastructure/repositories/  # RemoteXxxRepository (HTTP/WS)
infrastructure/mappers/  # API response <-> domain (game/ já possui mappers; matchmaking/ ainda parseia inline)
presentation/views/      # <name>_screen.tscn + <name>_screen.gd
presentation/viewmodels/ # extends BaseViewModel
```

- Mapper caveat: `game/` já possui `infrastructure/mappers/` desde Fase 1 (6 mappers); `matchmaking/` também possui desde Fase 2 (`matchmaking_player_mapper`, `matchmaking_found_event_mapper`). Novas features devem ter `infrastructure/mappers/`; legado já migrado.

- Dependency rule: view → viewmodel → usecase → repository. Repository interfaces (contracts) live in `core/application/contracts/` (e.g. `login_repository.gd`) and are `extends`-ed by the remote implementations.
- **Shared services come only from the `ServiceRegistry` autoload** (`HttpClient`, `WebSocketClient`, `NavigationService`, `UserRepository`, `MatchmakingRepository`). Never instantiate those yourself — features that do are assembled via their factory, e.g. `LoginFactory.create()` in the view's `_ready()`.
- To add a new screen: build the feature, then register its scene path in `core/presentation/navigation/app_routes.gd` and navigate with `ServiceRegistry.navigation_service().go_to(AppRoutes.X)` (or `NavigationService` injected into the viewmodel).
- `AppRoutes.GAME` points to `features/game/presentation/views/game_screen.tscn` — implemented; see "Game feature" below.
- Session state lives in the `SessionStore` autoload; persisted to `user://session.cfg` by `SessionPersistence` (defined in `ServiceRegistry`).
- Autoload order: `GlobalEnvironment` → `SessionStore` → `ServiceRegistry` (`game/project.godot:19`).

## Async & code style

- All I/O is `await`-based: repositories `await _http_client.http_post(...)`, usecases `await` repositories, viewmodels `await` usecases and emit `loading_changed` / `error_changed` signals (`BaseViewModel`). Views connect to those signals and never block.
- `HttpClient` returns `HttpResponse` (`.success`, `.body` Dictionary, `.error_message`). Endpoints are paths relative to `API_BASE_URL` (e.g. `/user/auth`); the Bearer token is attached automatically via `SessionStoreAuthProvider`. All requests share one global timeout (`HttpClient.REQUEST_TIMEOUT_SECONDS`) — never add per-call timeouts; without it a non-responding server hangs every `await` and loading states forever.
- WebSocket: `WebSocketClient` exposes signals (`connected`, `disconnected`, `connection_error`, `message_received`) — repositories subscribe in their `_init`. Matchmaking protocol: event `MATCHMAKING_GAME`, status `FOUNDED`, default gameMode `CATACLYSM`; see `RemoteMatchmakingRepository`.
- Reusable UI components live in `assets/components/*.tscn` (e.g. `PasswordInput.shake()`, error labels with `show_error()`); button styles in `assets/styles/buttons/` are named `<color>_button_<state>` (`orange_button_default/hover/pressed/home`).
- Tab indentation (Godot default). `* text=auto eol=lf` via `.gitattributes`; `.godot/` is gitignored — never commit it.
## Game feature (implemented)

`features/game/` exists and follows the same layered pattern as `matchmaking/`
(`game/` já possui `infrastructure/mappers/` desde Fase 1 — 6 mappers):

```
application/usecases/game_usecase.gd
domain/models/            # game_board.gd, game_cell.gd, game_word.gd,
                          # game_player_state.gd, game_power.gd, game_internal_event.gd
domain/game_power_catalog.gd   # power metadata: scope GLOBAL/CELL, offensive, usable while frozen
infrastructure/repositories/remote_game_repository.gd
main/factory/game_factory.gd   # GameFactory.bind(view) — consumes the MatchmakingFoundEvent navigation payload
presentation/views/       # game_screen.tscn + game_screen.gd (+ dashed_slot_frame.gd)
presentation/viewmodels/game_viewmodel.gd
```

Flow: matchmaking emits `match_found(MatchmakingFoundEvent)` as a navigation payload →
`GameFactory.bind()` builds usecase + viewmodel → `view.setup(...)` calls
`RemoteGameRepository.start(game_id)`. The initial board snapshot arrives BEFORE
`start()` (during matchmaking); the repository buffers it in `_pending_*` fields and
flushes through the regular signals on `start()` — don't duplicate this mechanism.

WS events handled by `RemoteGameRepository` (confirmed against the backend and the
legacy MVP client):

- `PLAYER_ACTION_RESULT` / `TURN_EXPIRED` — `currentTurnPlayerId` and `turnEndsAt`
  may appear at root OR inside `data`; resolved via `_first_string()`, which checks
  `WebSocketMessage.raw` first, then `data`. No dedicated branch needed: generic
  handlers run before the event `match`.
- `GAME_OVER` — `data.winner.id`; repository clears game state afterwards.
- `PARTICIPANT_LEAVE` / `PARTICIPANT_DISCONNECTED` — opponent left, emitted as
  win by W.O. (`opponent_disconnected`); repository clears game state.
- `REMOVED_BECAUSE_INACTIVITY` — local player kicked for inactivity.
- `ERROR` — `message` field carries an error code string (not just free text),
  e.g. "stepped_on_trap" (with `data.x`/`data.y`), "player_are_immune",
  "player_not_in_game" — client branches on this string, it's not just a display
  message.

Board/inventory state arrives via `data.board` (`GameBoard.from_array`),
`data.words`, and `data.players[].inventory` (5 fixed slots, each a
`GamePower{id, type}` or null, parsed by `GamePlayerState.from_dictionary`).

Client sends actions as: `{"type": "PLAYER_ACTION", "gameId": ..., "action": {"type": "REVEAL", "position": {"x": int, "y": int}}}`

`WebSocketMessage.raw` (`core/infrastructure/network/websocket/websocket_message.gd`)
gives access to root-level fields beyond `event`/`message`/`data` — use it for any
root-vs-data ambiguity instead of assuming one or the other.