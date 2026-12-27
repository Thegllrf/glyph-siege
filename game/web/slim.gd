@tool
extends EditorScenePostImport
## Makes the pictures of a model small to download. Only the browser version uses it: tools/web_slim.py
## enters it in the import settings of its own copy of the project.

const QUALITY := 0.8
const SIDES := {
	BaseMaterial3D.TEXTURE_ALBEDO: 1024, BaseMaterial3D.TEXTURE_EMISSION: 1024, BaseMaterial3D.TEXTURE_NORMAL: 512,
	BaseMaterial3D.TEXTURE_ROUGHNESS: 512, BaseMaterial3D.TEXTURE_METALLIC: 512, BaseMaterial3D.TEXTURE_AMBIENT_OCCLUSION: 512,
}

var _done := {} # Old picture -> new one: roughness, metal and occlusion share theirs.


func _post_import(scene: Node) -> Object:
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var skin := part.mesh.surface_get_material(i) as BaseMaterial3D
			if skin == null:
				continue
			for slot: int in SIDES:
				var old := skin.get_texture(slot)
				if old != null and not old is PortableCompressedTexture2D:
					if not _done.has(old):
						_done[old] = _small(old.get_image(), SIDES[slot], slot == BaseMaterial3D.TEXTURE_NORMAL)
					skin.set_texture(slot, _done[old])
	print("slim: ", get_source_file(), ", ", _done.size(), " pictures")
	return scene


func _small(picture: Image, side: int, normal: bool) -> Texture2D:
	picture = picture.duplicate()
	if picture.is_compressed():
		picture.decompress()
	picture.clear_mipmaps()
	if picture.get_width() > side:
		picture.resize(side, side, Image.INTERPOLATE_LANCZOS)
	picture.convert(Image.FORMAT_RGB8)
	picture.generate_mipmaps(normal)
	var small := PortableCompressedTexture2D.new()
	small.keep_compressed_buffer = true # Otherwise nothing is written to the file.
	small.create_from_image(picture, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY, normal, QUALITY)
	return small
