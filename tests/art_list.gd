extends SceneTree
## Zapíše požadavky na grafiku (všechna ID P1–P3 se stavem dodáno/chybí).
## godot --headless --path . --script res://tests/art_list.gd -- vystupy/POZADAVKY_GRAFIKA.csv
## Ověří i shodu registru s předáním (predani/art/Podklady.csv).

const Art = preload("res://scripts/view/art.gd")


func _initialize() -> void:
	var a = Art.new()
	a.load_manifest()
	var out := "user://reports/chybejici_grafika.csv"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(a.requirements_csv())
	f.close()
	var code := 0
	var src := "res://predani/art/Podklady.csv"
	if FileAccess.file_exists(src):
		var want := {}
		for line in FileAccess.get_file_as_string(src).split("\n", false):
			var c := line.strip_edges().split(";")
			if c.size() > 1 and c[0] in ["P1", "P2", "P3"]:
				want[c[1]] = c[0]
		for id in want:
			if not Art.SPEC.has(id):
				printerr("Registr postrádá ", id)
				code = 1
			elif Art.SPEC[id].prio != want[id]:
				printerr("Jiná priorita u ", id, ": ", Art.SPEC[id].prio, " vs ", want[id])
				code = 1
		for id in Art.SPEC:
			if not want.has(id):
				printerr("Registr má navíc ", id)
				code = 1
		print("Podklady.csv P1–P3: %d ID, registr: %d ID" % [want.size(), Art.SPEC.size()])
	print("Chybí %d z %d ID → %s" % [a.missing_ids().size(), Art.SPEC.size(), out])
	quit(code)
