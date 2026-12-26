# assets/Models

One folder per model: the Blender script or `.blend`, the exported `.glb`, and the renders that were looked at. 1 Blender unit =
1 stud; a weapon runs along +X from the grip; one object and one material per part. Pipeline: `docs/Pipelines.md` (2).
Which set stands where: `docs/systems/Dressing.md`. Before an upload: `tools/blender/check_faces.py`.
`opening/` is the stage of the first-join film: `tools/blender/make_opening.py`, `docs/systems/Opening.md`.
The first one, `tools/blender/make_sword.py`, writes its GLB and four renders to the folder in `TLK_OUT`.
`firebowl/` is the fire bowl of the lobby (`make_firebowl.py`, `tools/LightLobby`); `skins/` the swords, bows and shields a player can wear (`make_skins.py`, `tools/BuildWeaponModels`).
