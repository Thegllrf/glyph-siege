extends SceneTree
## Every spatial shader hands its colours to the renderer through scene/renderer.gdshaderinc,
## or they come out darker in the compatibility renderer.
## godot --headless --path game -s res://scene/tests/test_colours.gd

const INCLUDE := '#include "res://scene/renderer.gdshaderinc"'
## Take them off the list when they are done.
const LATER := [
	"res://shot/pulse.gdshader", # Waits for the claim S17-MUZZLE.
	"res://fx/spark.gdshader", "res://shot/blast.gdshader", "res://shot/flare.gdshader", # Done on try/elements.
]


func _initialize() -> void:
	var note := RegEx.create_from_string("//[^\\n]*|/\\*[\\s\\S]*?\\*/")
	# What counts is the last value that a colour gets.
	var paint := RegEx.create_from_string("\\b(ALBEDO|EMISSION)(\\.\\w+)?\\s*[-+*/]?=[^=][^;]*;")
	var seen := 0
	var failures := 0
	for path in _shaders("res://"):
		var code := FileAccess.get_file_as_string(path)
		var included := INCLUDE in code
		code = note.sub(code, "", true)
		if not "shader_type spatial" in code or path in LATER:
			continue
		seen += 1
		var last := {}
		for hit in paint.search_all(code):
			last[hit.get_string(1)] = hit.get_string()
		for name: String in last:
			if not included or not ("shown(" in last[name] or "added(" in last[name]):
				failures += 1
				push_error("%s: %s does not go through shown() or added()" % [path, name])
	if seen < 30:
		failures += 1
		push_error("only %d shaders found" % seen)
	print("colours: ok" if failures == 0 else "colours: %d failed" % failures)
	quit(mini(failures, 1))


func _shaders(folder: String) -> PackedStringArray:
	var found := PackedStringArray()
	for name in DirAccess.get_files_at(folder):
		if name.ends_with(".gdshader"):
			found.append(folder.path_join(name))
	for name in DirAccess.get_directories_at(folder):
		if not name.begins_with("."):
			found.append_array(_shaders(folder.path_join(name)))
	return found
