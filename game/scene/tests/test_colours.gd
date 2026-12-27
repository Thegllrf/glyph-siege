extends SceneTree
## Every spatial shader hands its colours to the renderer through scene/renderer.gdshaderinc,
## or they come out darker in the compatibility renderer.
## And in the browser nothing uses an `instance uniform`: it has room for 64 things that do, a fight has hundreds.
## godot --headless --path game -s res://scene/tests/test_colours.gd

const INCLUDE := '#include "res://scene/renderer.gdshaderinc"'
## Take them off the list when they are done.
const LATER := [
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
	for path in _shaders("res://", true):
		if _takes_a_place(note.sub(FileAccess.get_file_as_string(path), "", true)):
			failures += 1
			push_error("%s: an instance uniform outside of the #else of RENDERER_COMPATIBILITY, see foes/crowd.gd" % path)
	if seen < 30:
		failures += 1
		push_error("only %d shaders found" % seen)
	print("colours: ok" if failures == 0 else "colours: %d failed" % failures)
	quit(mini(failures, 1))


## Whether an `instance uniform` is left when the code is made for the browser.
func _takes_a_place(code: String) -> bool:
	const ASKED := "CURRENT_RENDERER == RENDERER_COMPATIBILITY"
	var within: Array[int] = [] # For every #if around a line: 1 in the part for the browser, -1 in the other, 0 for any other question.
	for line in code.split("\n"):
		line = line.strip_edges()
		if line.begins_with("#if"):
			within.append(int(line == "#if " + ASKED))
		elif line.begins_with("#else"):
			within[-1] *= -1
		elif line.begins_with("#elif"):
			within[-1] = 0
		elif line.begins_with("#endif"):
			within.pop_back()
		elif "instance uniform" in line and not -1 in within: # Also behind a #define.
			return true
	return false


func _shaders(folder: String, parts := false) -> PackedStringArray:
	var found := PackedStringArray()
	for name in DirAccess.get_files_at(folder):
		if name.ends_with(".gdshader") or parts and name.ends_with(".gdshaderinc"):
			found.append(folder.path_join(name))
	for name in DirAccess.get_directories_at(folder):
		if not name.begins_with("."):
			found.append_array(_shaders(folder.path_join(name), parts))
	return found
