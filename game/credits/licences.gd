extends RefCounted
## The licences of everything in the game that others made: the engine with its components, and the fonts.
## The same texts lie beside the game in every package (tools/package.sh).

const FONTS := "res://fonts/OFL.txt" # Named in the include_filter of both export presets.


static func godot() -> String:
	var parts := PackedStringArray(["GODOT ENGINE %s\nhttps://godotengine.org/license\n\n%s" % [version(), Engine.get_license_text().strip_edges()],
		"THIRD-PARTY COMPONENTS OF THE ENGINE"])
	for component: Dictionary in Engine.get_copyright_info():
		var lines := PackedStringArray([component.name])
		for part: Dictionary in component.parts:
			for holder: String in part.copyright:
				lines.append("  (c) " + holder)
			lines.append("  License: " + part.license)
		parts.append("\n".join(lines))
	parts.append("TEXTS OF THESE LICENSES")
	var texts := Engine.get_license_info()
	for id: String in texts:
		parts.append("%s\n\n%s" % [id, texts[id].strip_edges()])
	return "\n\n".join(parts) + "\n"


static func fonts() -> String:
	return FileAccess.get_file_as_string(FONTS)


static func version() -> String:
	var info := Engine.get_version_info()
	return "%d.%d.%d" % [info.major, info.minor, info.patch]
