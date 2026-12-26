# scripts/Client/UI

Client **UI modules** (per-screen logic/components) managed by `UIController`. Synced to
`StarterPlayer.StarterPlayerScripts.Client.UI` by both place project files.

Actual screens/layouts (parchment death panel, Hub menus, field HUD, ...) are built in the
UI phase.

Every screen takes its colours, letters and surfaces from `Theme.luau` (bordeaux = a way out, green = a way forward).
`ProfileUI.luau` is the profile's window; its four pages and what they share are in `ProfilePages/`, and `SkinArt.luau` draws a skin's model in a square.
`PromptUi.luau` is what "press E" looks like in both places. (This README is ignored by Rojo.)
