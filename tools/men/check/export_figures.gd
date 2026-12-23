extends SceneTree
## Writes every soldier of the game (and a few captains) as plain numbers, for tools/men/check/clash.py:
## godot --headless --path . --script res://tools/men/check/export_figures.gd -- OUT_DIR [kind,kind,...]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var kinds: Array = Array(args[1].split(",")) if args.size() > 1 else (load("res://scripts/battle/battle_view.gd").MESHES + ["captain_0", "captain_1", "captain_2", "captain_3"])
	var list: Array = []
	for lv in 3:
		Figures.level = lv
		for kind: String in kinds:
			if kind == "hero" or (kind.begins_with("captain_") and lv > 0):
				continue
			var st := Figures._st()
			if kind.begins_with("captain_"):
				var look := Aspetto.standard()
				look["armour"] = int(kind.get_slice("_", 1))
				look["cloak"] = 3
				look["emblem"] = 2
				look["hat"] = [2, 5, 7, 9][look["armour"]]
				st.set_id = Men.SETS["sword"]
				HeroFigure._wear(st, look, false)
				Gear.sword(st, 0.86, 0.025, Figures.GOLD)
				Gear.hip(st)
				HeroFigure._shield(st, look)
			else:
				Outfits.soldier(st, kind)
			var name := "%s.%d" % [kind, lv]
			var f := FileAccess.open(out.path_join(name + ".bin"), FileAccess.WRITE)
			f.store_buffer(st.pos.to_byte_array())
			f.store_buffer(st.nrm.to_byte_array())
			f.store_buffer(st.uvs.to_byte_array())
			f.store_buffer(st.rig.to_byte_array())
			f.store_buffer(st.idx.to_byte_array())
			f.close()
			list.append({"name": name, "verts": st.pos.size(), "idx": st.idx.size(), "marks": st.marks, "set": 0 if kind.begins_with("captain_") else Outfits.set_of(kind)})
	Figures.level = 0
	var j := FileAccess.open(out.path_join("figures.json"), FileAccess.WRITE)
	j.store_string(JSON.stringify(list))
	j.close()
	var img := Men._moves()
	var m := FileAccess.open(out.path_join("moves.bin"), FileAccess.WRITE)
	img = img.duplicate()
	img.convert(Image.FORMAT_RGBAF)
	m.store_32(img.get_width())
	m.store_32(img.get_height())
	m.store_buffer(img.get_data())
	m.close()
	print("figures ", list.size())
	quit()
