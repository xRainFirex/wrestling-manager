extends RefCounted
class_name Portraits

## Shared image handling for anything that can carry a picture inside the save file itself
## (PlayerProfile has its own long-standing version of this; this is the same idea - crop to a
## centred square, shrink to SIZE, keep as PNG bytes - for the newer carriers: Wrestler.portrait_png
## and Promotion.logo_png, both filled in by a mod's Importer.get_portrait entries, or left empty
## for a generated one).

const SIZE: int = 256


## `source`, cropped to a centred square and shrunk to SIZE x SIZE, as PNG bytes ready for an
## @export PackedByteArray. Empty if `source` is null or unusable.
static func make_square_png(source: Image, size: int = SIZE) -> PackedByteArray:
	if source == null or source.is_empty():
		return PackedByteArray()
	var image: Image = source.duplicate()
	if image.is_compressed():
		image.decompress()
	var side: int = mini(image.get_width(), image.get_height())
	@warning_ignore("integer_division")
	var crop := Rect2i((image.get_width() - side) / 2, (image.get_height() - side) / 2, side, side)
	image = image.get_region(crop)
	image.resize(size, size, Image.INTERPOLATE_LANCZOS)
	return image.save_png_to_buffer()


## Reads an image file from disk and returns it as square PNG bytes (see make_square_png) -
## "" / empty if the path can't be read as an image.
static func load_square_png(path: String, size: int = SIZE) -> PackedByteArray:
	var image: Image = Image.load_from_file(path)
	if image == null or image.is_empty():
		return PackedByteArray()
	return make_square_png(image, size)


## The texture for a stretch of PNG bytes (from a Wrestler/Promotion's portrait field), or null
## if it's empty or unreadable. Callers should cache the result (not @export - rebuilt on demand).
static func texture_from_png(png_bytes: PackedByteArray) -> Texture2D:
	if png_bytes.is_empty():
		return null
	var image := Image.new()
	if image.load_png_from_buffer(png_bytes) != OK:
		return null
	return ImageTexture.create_from_image(image)
