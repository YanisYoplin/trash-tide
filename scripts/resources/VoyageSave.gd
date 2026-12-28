extends RefCounted
## Plain data for one voyage. Nothing here touches the scene, autoloads or live
## player save path. Tests use scratch files; the autosaver uses a worker.

## V1 = Phase 8.5. V2 keeps the ending flag, stream stats and imported grid size.
## V3 adds Captain's Mastery and crew ships. Older builds must not discard these.
## V4 protects new skills, refits and larger holds from v3 backup recovery.
## V5 protects the new tools and charters from v4 backup recovery.
## V6 keeps Fleet Command purchases, orders and lifetime catches together.
## Older voyages still load and get archived before their first new checkpoint.
const SAVE_VERSION: int = 6
const BACKUP_COUNT: int = 3
const DIGEST_SIZE: int = 32 # SHA-256 of the compressed file, including its header.
const MAX_BYTES: int = 128 * 1024 * 1024 # File format safety limit, not a gameplay cap.

var primary: String
var success: bool = false


func _init(path: String) -> void:
	primary = path


func backup_path(index: int) -> String:
	return primary.get_basename() + ".bak%d" % clampi(index, 1, BACKUP_COUNT)


## Keep a separate, verified set outside the rotating slots. A second import
## or New Game gets its own name; it never overwrites a previous archive.
func archive(suffix: String) -> String:
	var stem: String = primary.get_basename() + suffix
	var target: String = stem + ".dat"
	var number: int = 1
	while _archive_exists(target):
		number += 1
		target = "%s_%d.dat" % [stem, number]
	for i: int in range(BACKUP_COUNT + 1):
		var src: String = primary if i == 0 else backup_path(i)
		if not FileAccess.file_exists(src):
			continue
		var dest: String = target if i == 0 else SaveCodec.backup_path(target, i)
		if DirAccess.copy_absolute(ProjectSettings.globalize_path(src), ProjectSettings.globalize_path(dest)) != OK:
			return ""
		var digest: String = FileAccess.get_sha256(src)
		if digest.is_empty() or digest != FileAccess.get_sha256(dest):
			return ""
	return target


static func _archive_exists(path: String) -> bool:
	if FileAccess.file_exists(path):
		return true
	for i: int in range(1, BACKUP_COUNT + 1):
		if FileAccess.file_exists(SaveCodec.backup_path(path, i)):
			return true
	return false


func erase() -> bool:
	# Keep the current save if any of the older ones couldn't be removed.
	var paths: Array[String] = [primary + ".tmp"]
	for i: int in range(BACKUP_COUNT, 0, -1):
		paths.append(backup_path(i))
	paths.append(primary)
	for path: String in paths:
		if FileAccess.file_exists(path) and DirAccess.remove_absolute(path) != OK:
			return false
	return true


## Take copies on the game thread. A plough or chat dump can change both
## arrays again on the very next tick, while the worker is still packing.
static func grid_snapshot(field: TrashField) -> Dictionary:
	return {"size": field.size, "ocean_seed": field.field_seed, "total": field.total_trash,
		"removed": field.removed, "lucky": field.lucky_duck(), "alive": field.alive.duplicate(),
		"overrides": field.type_override.duplicate()}


## Every cell is a signed 32-bit mask. Save pairs (repeat count, mask) so a
## long stretch of blue water costs just two numbers, even in the final 1%.
static func encode_masks(masks: PackedInt32Array) -> PackedInt32Array:
	var runs := PackedInt32Array()
	var start: int = 0
	while start < masks.size():
		var mask: int = masks[start]
		var stop: int = start + 1
		while stop < masks.size() and masks[stop] == mask:
			stop += 1
		runs.append(stop - start)
		runs.append(mask)
		start = stop
	return runs


static func decode_masks(runs: PackedInt32Array, cells: int) -> PackedInt32Array:
	var masks := PackedInt32Array()
	if cells <= 0 or cells * TrashField.SLOTS > MAX_BYTES or runs.size() % 2 != 0 or runs.size() > cells * 2:
		return masks
	masks.resize(cells)
	var offset: int = 0
	for i: int in range(0, runs.size(), 2):
		var count: int = runs[i]
		if count <= 0 or count > cells - offset:
			return PackedInt32Array()
		var mask: int = runs[i + 1]
		for j: int in range(offset, offset + count):
			masks[j] = mask
		offset += count
	return masks if offset == cells else PackedInt32Array()


## Validate and rebuild derived counts *before* committing any player state.
## A chat dump can increase total indefinitely; only remaining is grid-limited.
static func unpack_grid(data: Dictionary, balance: BalanceDef) -> bool:
	var side: int = maxi(balance.grid_size, 8)
	var n: int = side * side
	if not data.get("size") is int or data["size"] != side or not data.get("ocean_seed") is int \
			or not data.get("runs") is PackedInt32Array or not data.get("overrides") is PackedByteArray \
			or not data.get("total") is int or not data.get("removed") is int or not data.get("lucky") is Vector2i:
		return false
	var total: int = data.total
	var removed: int = data.removed
	var lucky: Vector2i = data.lucky
	if total <= 0 or removed < 0 or removed > total or total - removed > n * TrashField.SLOTS:
		return false
	if lucky != Vector2i(-1, -1) and (lucky.x < 0 or lucky.x >= n or lucky.y < 0 or lucky.y >= TrashField.SLOTS):
		return false
	var overrides: PackedByteArray = data.overrides
	if overrides.size() != n * TrashField.SLOTS:
		return false
	var alive: PackedInt32Array = decode_masks(data.runs, n)
	if alive.is_empty():
		return false
	# Native byte-array searches keep the common case (no overrides) fast.
	var checked: int = overrides.count(TrashField.NO_OVERRIDE)
	if checked != overrides.size():
		for ty: int in maxi(balance.trash_types.size(), 1):
			var key: int = overrides.find(ty)
			while key >= 0:
				@warning_ignore("integer_division")
				var cell: int = key / TrashField.SLOTS
				if (alive[cell] & (1 << (key % TrashField.SLOTS))) == 0:
					return false
				checked += 1
				key = overrides.find(ty, key + 1)
		if checked != overrides.size():
			return false
	var counts := PackedByteArray()
	counts.resize(n)
	var remaining: int = 0
	for i: int in n:
		var bits: int = alive[i] & TrashField.MASK32
		var count: int = 0
		while bits != 0:
			bits &= bits - 1 # clear the lowest set bit, including slot 31
			count += 1
		counts[i] = count
		remaining += count
	if remaining != total - removed:
		return false
	data.alive = alive
	data.counts = counts
	data.erase("runs")
	return true


## The generated ocean supplies the seeded mix and slot positions. Only the
## surviving slots, moved pieces and guaranteed duck can differ from that sea.
static func apply_grid(data: Dictionary, field: TrashField) -> void:
	field.alive = data.alive
	field.type_override = data.overrides
	field.count = data.counts
	field.total_trash = data.total
	field.removed = data.removed
	field.remaining = field.total_trash - field.removed
	var lucky: Vector2i = data.lucky
	field._lucky_cell = lucky.x
	field._lucky_slot = lucky.y
	field.clear_dirty()
	field.chunk_counts.fill(0)
	field.trash_cells = 0
	field.clean_age.fill(TrashField.CLEAN_AGE_SETTLED)
	for i: int in field.count.size():
		if field.count[i] > 0:
			field.clean_age[i] = 0
			field.trash_cells += 1
			field.chunk_counts[field.chunk_of_index(i)] += field.count[i]


## Build a separate Progress so a bad hotbar, skill or upgrade in the main
## save cannot leak into a backup. No purchases, coin deductions or shows.
static func unpack_progress(data: Dictionary, shop: ShopDef) -> Progress:
	if not data.get("levels") is Dictionary or not data.get("slots") is PackedStringArray \
			or not data.get("active_slot") is int:
		return null
	var p := Progress.new(shop)
	var levels: Dictionary = data.levels
	for id: Variant in levels:
		if not id is StringName or not levels[id] is int:
			return null
		var u: UpgradeDef = shop.find(id)
		if u == null or levels[id] < 1 or levels[id] > u.max_level:
			return null
		# Levels are stored in no particular order. Check prerequisites only
		# after rebuilding the gear, but never stack two rentals from one map.
		if u.charter and p.active_charter() != null:
			return null
		p.apply(u, levels[id])
	var charter: UpgradeDef = p.active_charter()
	if charter != null and (not data.get("ocean_number") is int or data.ocean_number < charter.requires_ocean
			or p.level(charter.requires) < charter.requires_level):
		return null
	if p.level(&"hire_crew") > p.boat.crew_stations.size():
		return null
	var slots: PackedStringArray = data.slots
	var active: int = data.active_slot
	if slots.size() != p.slots.size() or active < 0 or active >= slots.size():
		return null
	p.slots.fill(null)
	for i: int in slots.size():
		if slots[i].is_empty():
			continue
		var id := StringName(slots[i])
		if p.slot_of(id) >= 0:
			return null
		for tool: ToolDef in p.owned_tools:
			if tool.id == id and not tool.passive:
				p.slots[i] = tool
		if p.slots[i] == null:
			return null
	if p.slots[active] == null:
		return null
	p.active_slot = active
	# Optional in v3. Recheck each preference against this voyage's hires
	# and tools. A bad preference shouldn't cost the player a whole voyage.
	var choices: Variant = data.get("crew_tools")
	if choices is Dictionary:
		for station: int in CrewDef.active_count(p, p.boat):
			var kind: Variant = choices.get(station)
			if kind is StringName:
				CrewDef.assign(p, station, kind)
	return p


## Called on the worker with an isolated snapshot. FileAccess compresses on
## close, so check the finished file before moving a single existing save.
func write(data: Dictionary, rotate: bool = true) -> void:
	success = false
	data.save_version = SAVE_VERSION
	data.runs = encode_masks(data.alive)
	data.erase("alive")
	var payload: PackedByteArray = var_to_bytes(data)
	if payload.is_empty() or payload.size() > MAX_BYTES:
		return
	var temp: String = primary + ".tmp"
	var file := FileAccess.open_compressed(temp, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if file == null or not file.store_buffer(payload):
		return
	file.close()
	var raw := FileAccess.open(temp, FileAccess.READ_WRITE)
	if raw == null or raw.get_length() > MAX_BYTES:
		return
	var bytes: PackedByteArray = raw.get_buffer(raw.get_length())
	if bytes.size() != raw.get_length() or not _valid_header(bytes, payload.size()):
		return
	if not raw.store_buffer(_digest(bytes)):
		return
	raw.close()
	if _read_bytes(temp) != payload:
		return
	# If we loaded a backup, leave it in place rather than promoting a
	# corrupt primary (which might push our last good backup off the end).
	if rotate and FileAccess.file_exists(primary):
		for i: int in range(BACKUP_COUNT, 0, -1):
			var src: String = primary if i == 1 else backup_path(i - 1)
			if FileAccess.file_exists(src) and DirAccess.rename_absolute(src, backup_path(i)) != OK:
				return
	success = DirAccess.rename_absolute(temp, primary) == OK


static func _digest(bytes: PackedByteArray) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish()


## A truncated Godot compressed header could request huge buffers. Check it
## and the digest on the raw file *before* asking the engine to decompress.
static func _valid_header(bytes: PackedByteArray, expected: int) -> bool:
	if bytes.size() < 24 or bytes.slice(0, 4) != "GCPF".to_ascii_buffer() \
			or bytes.slice(-4) != "GCPF".to_ascii_buffer() or bytes.decode_u32(4) != FileAccess.COMPRESSION_ZSTD:
		return false
	var length: int = bytes.decode_u32(12)
	var block: int = bytes.decode_u32(8)
	if length < 1 or length > MAX_BYTES or (expected > 0 and length != expected) or block < 1 or block > MAX_BYTES:
		return false
	@warning_ignore("integer_division")
	var blocks: int = length / block + 1
	var size: int = 20 + 4 * blocks
	if size > bytes.size():
		return false
	for i: int in blocks:
		size += bytes.decode_u32(16 + i * 4)
	return size == bytes.size()


static func _read_bytes(path: String) -> PackedByteArray:
	var raw := FileAccess.open(path, FileAccess.READ)
	if raw == null or raw.get_length() <= DIGEST_SIZE or raw.get_length() > MAX_BYTES + DIGEST_SIZE:
		return PackedByteArray()
	var bytes: PackedByteArray = raw.get_buffer(raw.get_length() - DIGEST_SIZE)
	if _digest(bytes) != raw.get_buffer(DIGEST_SIZE) or not _valid_header(bytes, 0):
		return PackedByteArray()
	raw.close()
	var file := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if file == null or file.get_length() != bytes.decode_u32(12):
		return PackedByteArray()
	return file.get_buffer(file.get_length())


static func read(path: String) -> Dictionary:
	var bytes: PackedByteArray = _read_bytes(path)
	if bytes.is_empty():
		return {}
	# Plain Variants only. Never deserialize a script or object from a save.
	var value: Variant = bytes_to_var(bytes)
	if not value is Dictionary:
		return {}
	return value
