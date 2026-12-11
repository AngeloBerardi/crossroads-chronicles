class_name ModelPack
extends Resource
## Meshes made outside the engine (tools/make_horse.py), kept as plain arrays so the game can
## weld them with the rest of a figure. `parts` maps "name/lod" to
## [positions, normals, colours, rig (UV2), indices].

@export var parts: Dictionary = {}
