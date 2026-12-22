class_name Salvataggio
## The campaign on disk. A save is written beside the old one and takes its place only when it is whole,
## so that a phone that dies halfway never leaves half a campaign; the one of a few days before is kept as
## a second chance, and the campaign that a new one replaces is put on the shelf.

const MAIN := "campaign.json"
const PREV := "campaign.prima.json"       # a few days older
const TMP := "campaign.nuova.json"
const SHELF := "campaign.scaffale.json"   # the campaign that a new one has replaced
const SPARE_HOURS := 72.0
static var folder := "user://"            # the tests write elsewhere

static func write(d: Dictionary) -> bool:
	var f := FileAccess.open(folder + TMP, FileAccess.WRITE)
	if f == null:
		return false
	var text := JSON.stringify(d)
	f.store_string(text)
	var whole := f.get_error() == OK
	f.close()
	if not whole or _length(TMP) < text.length():
		DirAccess.remove_absolute(folder + TMP)
		return false          # no room left: the old save stays as it was
	if FileAccess.file_exists(folder + MAIN):
		var spare := _hours(PREV)
		var now := float(d.get("hours", 0.0))
		if spare < 0.0 or now < spare or now - spare > SPARE_HOURS:
			DirAccess.copy_absolute(folder + MAIN, folder + PREV)
	return DirAccess.rename_absolute(folder + TMP, folder + MAIN) == OK

static func _length(path: String) -> int:
	var f := FileAccess.open(folder + path, FileAccess.READ)
	return int(f.get_length()) if f else 0

## when the spare was made, read from its first bytes ("hours" is among the first keys): -1 if there is none
static func _hours(path: String) -> float:
	var f := FileAccess.open(folder + path, FileAccess.READ)
	if f == null:
		return -1.0
	var head := f.get_buffer(400).get_string_from_ascii()
	var at := head.find("\"hours\":")
	return head.substr(at + 8).to_float() if at >= 0 else -1.0

static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(folder + path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(folder + path))
	if not (d is Dictionary) or not (d.get("hero") is Dictionary) or (d.get("parties", []) as Array).is_empty():
		return {}
	return d

## the saves that can be tried, best first
static func candidates() -> Array:
	return [MAIN, PREV].map(func(p): return read(p)).filter(func(d): return not d.is_empty())

static func best() -> Dictionary:
	var d := read(MAIN)
	return d if not d.is_empty() else read(PREV)

## a new campaign begins: the one that was being played goes on the shelf
static func shelve() -> void:
	if not read(MAIN).is_empty():
		DirAccess.rename_absolute(folder + MAIN, folder + SHELF)
	if FileAccess.file_exists(folder + PREV):
		DirAccess.remove_absolute(folder + PREV)

## take back the campaign on the shelf; the present one takes its place there
static func swap() -> void:
	if read(SHELF).is_empty():
		return
	if FileAccess.file_exists(folder + MAIN):
		DirAccess.rename_absolute(folder + MAIN, folder + TMP)
	DirAccess.rename_absolute(folder + SHELF, folder + MAIN)
	if FileAccess.file_exists(folder + TMP):
		DirAccess.rename_absolute(folder + TMP, folder + SHELF)
	if FileAccess.file_exists(folder + PREV):
		DirAccess.remove_absolute(folder + PREV)
