class_name SaveCodec
extends RefCounted
## Turns a game into a small file and back (spec section 19). Pure functions:
## no nodes, no autoloads, so the tests can use every one of them, and the
## heavy work can run on another thread.
##
## A save file is:
##   "TTIDE"            so we never read some other file by mistake
##   format version     (SaveCodec.VERSION, see migrate())
##   size + fingerprint of what follows (SHA-256), so a half-written or
##                      damaged file is spotted before anything uses it
##   the game itself    one Dictionary, compressed (ZSTD)
##
## The trash grid shrinks a lot first: neighbouring cells are often the same
## (all clean, or all full), so runs of equal cells are stored as "how many,
## which" pairs (run-length encoding).

## Bump this when the save's contents change, and add a step to migrate().
const VERSION: int = 1
const MAGIC: String = "TTIDE"
## No honest save comes close to this (bytes, unpacked).
const MAX_BYTES: int = 256 * 1024 * 1024

## What came out of reading a file.
enum Status { OK, MISSING, BROKEN, NEWER }


class Loaded:
	var status: Status = Status.MISSING
	var data: Dictionary = {}


# =============================================================================
# Shrinking the trash grid
# =============================================================================

## [5, 5, 5, 0, 0] -> [3, 5, 2, 0] (pairs of: how many, which value).
static func rle_encode(values: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	var n: int = values.size()
	var i: int = 0
	while i < n:
		var v: int = values[i]
		var j: int = i + 1
		while j < n and values[j] == v:
			j += 1
		out.append(j - i)
		out.append(v)
		i = j
	return out


## The reverse. Returns an empty array if the runs don't add up to `size`.
static func rle_decode(pairs: PackedInt32Array, size: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if pairs.size() % 2 != 0 or size < 0:
		return out
	var total: int = 0
	for k: int in range(0, pairs.size(), 2):
		if pairs[k] <= 0:
			return out
		total += pairs[k]
	if total != size:
		return out
	out.resize(size)
	var at: int = 0
	for k: int in range(0, pairs.size(), 2):
		var v: int = pairs[k + 1]
		for _n: int in pairs[k]:
			out[at] = v
			at += 1
	return out


## Pieces that were moved or dropped remember their own type (TrashField.
## type_override: one byte per slot, nearly all `empty`). Keeps only the
## slots that differ, as {"keys": which slots, "types": their types}.
static func sparse_encode(bytes: PackedByteArray, empty: int) -> Dictionary:
	var keys := PackedInt32Array()
	var types := PackedByteArray()
	# Look at 8 slots at a time (as one big number): almost all are empty.
	var blank := PackedByteArray()
	blank.resize(8)
	blank.fill(empty)
	var skip: int = blank.decode_s64(0)
	@warning_ignore("integer_division")
	var eights: int = bytes.size() / 8
	var chunks: PackedInt64Array = bytes.slice(0, eights * 8).to_int64_array()
	for c: int in eights:
		if chunks[c] == skip:
			continue
		for k: int in range(c * 8, c * 8 + 8):
			if bytes[k] != empty:
				keys.append(k)
				types.append(bytes[k])
	for k: int in range(eights * 8, bytes.size()):
		if bytes[k] != empty:
			keys.append(k)
			types.append(bytes[k])
	return {"keys": keys, "types": types}


## The reverse; values of `below` or more are skipped (they mean nothing here).
static func sparse_decode(packed: Dictionary, size: int, empty: int, below: int = 256) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(size)
	out.fill(empty)
	if not (packed.get("keys") is PackedInt32Array) or not (packed.get("types") is PackedByteArray):
		return out
	var keys: PackedInt32Array = packed["keys"]
	var types: PackedByteArray = packed["types"]
	for k: int in mini(keys.size(), types.size()):
		if keys[k] >= 0 and keys[k] < size and types[k] < below:
			out[keys[k]] = types[k]
	return out


# =============================================================================
# Whole files
# =============================================================================

## The game as file bytes.
static func pack(data: Dictionary) -> PackedByteArray:
	var raw: PackedByteArray = var_to_bytes(data)
	var small: PackedByteArray = raw.compress(FileAccess.COMPRESSION_ZSTD)
	var out: PackedByteArray = MAGIC.to_ascii_buffer()
	var head := PackedByteArray()
	head.resize(12)
	head.encode_u32(0, VERSION)
	head.encode_u32(4, raw.size())
	head.encode_u32(8, small.size())
	out.append_array(head)
	out.append_array(_fingerprint(small))
	out.append_array(small)
	return out


## File bytes back into a game (checked, and brought up to date).
static func unpack(bytes: PackedByteArray) -> Loaded:
	var res := Loaded.new()
	res.status = Status.BROKEN
	var m: int = MAGIC.length()
	if bytes.size() < m + 12 + 32 or bytes.slice(0, m).get_string_from_ascii() != MAGIC:
		return res
	var version: int = bytes.decode_u32(m)
	var raw_size: int = bytes.decode_u32(m + 4)
	var small_size: int = bytes.decode_u32(m + 8)
	if version > VERSION:
		res.status = Status.NEWER
		return res
	var start: int = m + 12 + 32
	if raw_size <= 0 or raw_size > MAX_BYTES or bytes.size() != start + small_size:
		return res
	var small: PackedByteArray = bytes.slice(start)
	if _fingerprint(small) != bytes.slice(m + 12, start):
		return res
	var raw: PackedByteArray = small.decompress(raw_size, FileAccess.COMPRESSION_ZSTD)
	if raw.size() != raw_size:
		return res
	var value: Variant = bytes_to_var(raw) # never runs code: objects aren't allowed
	if not (value is Dictionary):
		return res
	res.data = migrate(value, version)
	res.status = Status.OK
	return res


## Brings an older save up to today's format, one version at a time.
static func migrate(data: Dictionary, _from_version: int) -> Dictionary:
	# Version 1 is the first format, so there is nothing to change yet. When
	# VERSION becomes 2:  if _from_version < 2: data["new_thing"] = ...
	return data


## Writes the file safely: first a temporary copy, then a swap. If the PC
## dies halfway, the old save is still there.
static func write_file(path: String, data: Dictionary) -> Error:
	var bytes: PackedByteArray = pack(data)
	var tmp: String = path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_buffer(bytes)
	var err: Error = f.get_error()
	f.close()
	if err != OK:
		return err
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))


## TTIDE and VoyageSave share file names. Only open the TTIDE decoder when
## the header matches; a newer release's version must be protected, not lost.
static func is_ttide(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	return file != null and file.get_length() >= MAGIC.length() \
			and file.get_buffer(MAGIC.length()) == MAGIC.to_ascii_buffer()


static func read_file(path: String) -> Loaded:
	if not FileAccess.file_exists(path):
		return Loaded.new()
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		var failed := Loaded.new()
		failed.status = Status.BROKEN
		return failed
	return unpack(file.get_buffer(file.get_length()))


## savegame.dat -> savegame.bak1 (1 = newest).
static func backup_path(path: String, index: int) -> String:
	return "%s.bak%d" % [path.get_basename(), index]


## Pushes the backups along (2 -> 3, 1 -> 2) and copies the save into 1.
static func rotate_backups(path: String, count: int) -> void:
	if not FileAccess.file_exists(path) or count <= 0:
		return
	for i: int in range(count - 1, 0, -1):
		var from: String = backup_path(path, i)
		if FileAccess.file_exists(from):
			DirAccess.rename_absolute(ProjectSettings.globalize_path(from),
					ProjectSettings.globalize_path(backup_path(path, i + 1)))
	DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(backup_path(path, 1)))


static func _fingerprint(bytes: PackedByteArray) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	if not bytes.is_empty():
		h.update(bytes)
	return h.finish()


# =============================================================================
# Reading values safely (a save edited by hand must never crash the game)
# =============================================================================

static func num(d: Dictionary, key: String, fallback: float) -> float:
	var v: Variant = d.get(key, fallback)
	if (v is float or v is int) and is_finite(float(v)):
		return float(v)
	return fallback


static func whole(d: Dictionary, key: String, fallback: int) -> int:
	return int(num(d, key, float(fallback)))


static func flag(d: Dictionary, key: String, fallback: bool) -> bool:
	var v: Variant = d.get(key, fallback)
	return bool(v) if v is bool else fallback


static func part(d: Dictionary, key: String) -> Dictionary:
	var v: Variant = d.get(key, {})
	return v if v is Dictionary else {}


static func words(d: Dictionary, key: String) -> PackedStringArray:
	var v: Variant = d.get(key, PackedStringArray())
	return v if v is PackedStringArray else PackedStringArray()
