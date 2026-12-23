# Matcha

Independent game project built with **Godot 4.7.2 Standard** and **GDScript**.

## Economy

Matcha uses **points** only (no coins). Points earned in gameplay act as both score and currency.

## Project Structure

- `project.godot` — Godot project configuration (`PointsManager` autoload registered)
- `assets/` — Art, UI, shaders, and audio assets
- `scenes/` — Godot `.tscn` scene files
- `scripts/` — GDScript gameplay and core systems (`scripts/core/points_manager.gd`)
- `docs/` — Game Design Document (`docs/GDD.md`) and technical notes
- `tests/` — Automated and playtest scripts/notes
- `builds/` — Exported playable builds (gitignored)
