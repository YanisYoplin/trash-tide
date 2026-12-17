extends Node
## SaveSystem: game saves in user:// (the OS app-data folder).
##
## Phase 0 only sets up the constants. The full system arrives in Phase 9:
## autosave every 30 s / on milestones / on focus loss / on quit, 3 rotating
## backups, a run-length-encoded + compressed trash grid, save_version
## migrations, and offline earnings.

## Bump this whenever the save format changes, and add a migration step.
const SAVE_VERSION: int = 1
const SAVE_PATH: String = "user://savegame.dat"
const BACKUP_COUNT: int = 3


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


## user://savegame.bak1 ... bak3 (1 = newest).
func backup_path(index: int) -> String:
	return "user://savegame.bak%d" % clampi(index, 1, BACKUP_COUNT)
