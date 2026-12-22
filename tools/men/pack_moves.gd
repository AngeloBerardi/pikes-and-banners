extends SceneTree
## Turns the binary written by tools/men/make_men.py (moves) into the texture read by the shaders:
## godot --headless --path . --script res://tools/men/pack_moves.gd -- IN.bin res://assets/models/moves.res

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var f := FileAccess.open(args[0], FileAccess.READ)
	var w := f.get_32()
	var h := f.get_32()
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RGBAH, f.get_buffer(w * h * 8))
	var tex := ImageTexture.create_from_image(img)
	print("saved ", w, "x", h, " ", error_string(ResourceSaver.save(tex, args[1], ResourceSaver.FLAG_COMPRESS)))
	quit()
