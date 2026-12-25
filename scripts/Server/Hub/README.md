# scripts/Server/Hub

Server Services that run **only in the Kingdom Hub** place: the train, the forge, the chapel, the
practice racks, the houses' door and chests, the board, the people's names, the lights
(what each does for the player: `docs/systems/Lobby.md`). Synced to `ServerScriptService.Server.Hub` by `default.project.json` (the Hub
place) only.

The server Bootstrap auto-detects this folder and boots whatever Services it contains, so
adding a Hub-only service is just dropping a `*Service.luau` here.

(This README is ignored by Rojo.)
