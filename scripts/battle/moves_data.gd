class_name MovesData
extends RefCounted
## The movements of the men as numbers the code can read (Men.pose, Men.joints, Men.fists).
## OpenGL ES, on phones and in browsers, hands a texture back only as eight-bit colours between 0 and 1:
## asked to the texture, every bone would come back in the wrong place, and whoever is posed by the code
## (portraits, the captain, men who sit) would fall to pieces or vanish. So the picture inside
## assets/models/moves.res is read from the file itself, where it is whole.

const FILE := "res://assets/models/moves.res"

## to be called once before any figure is made (Game does)
static func prepare() -> void:
	if Men._img != null:
		return
	var img := read()
	if img == null:
		push_warning("moves.res: read back from the texture")
		return
	Men._joints.clear()
	Men._fists.clear()
	for b in Men.BONES.size() + 4:
		var c := img.get_pixel(b, 15)
		(Men._joints if b < Men.BONES.size() else Men._fists).append(Vector3(c.r, c.g, c.b))
	Men._img = img

## the picture of half floats stored in the file, or null if the file is not as expected
static func read(file := FILE) -> Image:
	var tex := load(file) as ImageTexture
	var raw := _unpack(FileAccess.get_file_as_bytes(file))
	if tex == null or raw.is_empty():
		return null
	var w := tex.get_width()
	var h := tex.get_height()
	var size := w * h * 8
	# the pixels are a packed array of bytes: its type (31), its length, then the bytes
	var at := raw.find(31)
	while at >= 0 and at + 8 + size <= raw.size():
		if raw.decode_u32(at) == 31 and raw.decode_u32(at + 4) == size:
			return Image.create_from_data(w, h, false, Image.FORMAT_RGBAH, raw.slice(at + 8, at + 8 + size))
		at = raw.find(31, at + 1)
	return null

## a resource saved compressed: "RSCC", way of packing, size of a block, whole size, size of each packed
## block, then the blocks
static func _unpack(src: PackedByteArray) -> PackedByteArray:
	if src.size() < 16 or src.slice(0, 4).get_string_from_ascii() != "RSCC":
		return src
	var mode := src.decode_u32(4)
	var block := src.decode_u32(8)
	var left := src.decode_u32(12)
	var n := left / block + 1
	var at := 16 + n * 4
	var out := PackedByteArray()
	for k in n:
		var packed := src.decode_u32(16 + k * 4)
		if left > 0:
			out.append_array(src.slice(at, at + packed).decompress(mini(block, left), mode))
		at += packed
		left -= mini(block, left)
	return out
