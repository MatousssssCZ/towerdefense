extends RefCounted
## Zápis archivu Bramblewatch_mereni_<build>.zip do user://reports/.
## Obsah: meta.json, data/, partie.csv, vlny.csv, veze.csv, prikazy.csv, Testy.csv, rozdily.md.

const Recorder = preload("res://scripts/measure/recorder.gd")
const Version = preload("res://scripts/core/version.gd")
const REPORT_DIR := "user://reports"
const DATA_FILES := {
	"data/Bitva.json": "res://data/Bitva.json",
	"data/Rozvrzeni.json": "res://data/Rozvrzeni.json",
	"data/Profil.json": "res://data/Profil.json",
	"data/Cile.json": "res://tests/reference/Cile.json",
}
const TESTS_FILE := "res://qa/Testy.csv"
const TESTS_TEMPLATE := "res://tests/reference/Testy.csv"


static func archive_name(suffix := "") -> String:
	return "Bramblewatch_mereni_%s%s.zip" % [Version.BUILD, suffix]


static func sha(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	return FileAccess.get_file_as_string(path).sha256_text()


## runs: pole Recorderů. meta_extra: doplňky do meta.json. extra: {název: text}.
static func write(runs: Array, meta_extra: Dictionary, extra: Dictionary, file_name: String) -> Dictionary:
	var err := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(REPORT_DIR))
	if err != OK:
		return {"ok": false, "error": "Nelze vytvořit složku %s (chyba %d)" % [REPORT_DIR, err]}
	var path := REPORT_DIR.path_join(file_name)
	var partie := PackedStringArray([Recorder.H_PARTIE])
	var vlny := PackedStringArray([Recorder.H_VLNY])
	var veze := PackedStringArray([Recorder.H_VEZE])
	var prikazy := PackedStringArray([Recorder.H_PRIKAZY])
	var counts := {"win": 0, "loss": 0, "abandoned": 0, "error": 0}
	var errors := []
	for r in runs:
		partie.append(r.partie_line())
		vlny.append_array(r.vlny_lines())
		veze.append_array(r.veze_lines())
		prikazy.append_array(r.prikazy_lines())
		counts[r.result] = int(counts.get(r.result, 0)) + 1
		if r.error != "":
			errors.append("%s: %s" % [r.run_id, r.error])
	var info := Engine.get_version_info()
	var meta := {
		"game": Version.GAME, "version": Version.VERSION, "build": Version.BUILD,
		"godot": "%s.%s.%s.%s" % [info.major, info.minor, info.patch, info.status],
		"created_utc": Time.get_datetime_string_from_system(true) + "Z",
		"map": Version.MAP, "step": "1/60 s", "seed": null,
		"fingerprints": {
			"Bitva.json": sha("res://data/Bitva.json"),
			"Rozvrzeni.json": sha("res://data/Rozvrzeni.json"),
			"Bitva+Rozvrzeni": (FileAccess.get_file_as_string("res://data/Bitva.json") + FileAccess.get_file_as_string("res://data/Rozvrzeni.json")).sha256_text(),
			"Profil.json": sha("res://data/Profil.json"),
		},
		"completed": runs.size(), "results": counts, "errors": errors,
	}
	meta.merge(meta_extra, true)
	var z := ZIPPacker.new()
	err = z.open(path)
	if err != OK:
		return {"ok": false, "error": "Nelze zapsat %s (chyba %d)" % [path, err]}
	_add(z, "meta.json", JSON.stringify(meta, "  ") + "\n")
	for name in DATA_FILES:
		var src: String = DATA_FILES[name]
		if FileAccess.file_exists(src):
			_add(z, name, FileAccess.get_file_as_string(src))
	_add(z, "partie.csv", "\n".join(partie) + "\n")
	_add(z, "vlny.csv", "\n".join(vlny) + "\n")
	_add(z, "veze.csv", "\n".join(veze) + "\n")
	_add(z, "prikazy.csv", "\n".join(prikazy) + "\n")
	var tests := TESTS_FILE if FileAccess.file_exists(TESTS_FILE) else TESTS_TEMPLATE
	if FileAccess.file_exists(tests):
		_add(z, "Testy.csv", FileAccess.get_file_as_string(tests))
	for name in extra:
		_add(z, name, extra[name])
	z.close()
	return {"ok": true, "path": path, "abs": ProjectSettings.globalize_path(path)}


static func _add(z: ZIPPacker, name: String, text: String) -> void:
	z.start_file(name)
	z.write_file(text.to_utf8_buffer())
	z.close_file()
