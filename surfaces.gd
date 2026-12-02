extends RefCounted

const PAINT_SHADER := preload("res://assets/worn_paint.gdshader")
const SIZE := 128
const KINDS := {
	"#747d4e": "grass", "#4c5151": "asphalt", "#827966": "dirt",
	"#a78d60": "dirt", "#a39476": "dirt", "#797873": "concrete",
	"#726153": "boards", "#82745e": "boards", "#927657": "wood",
	"#a18157": "wood", "#353837": "roof", "#474b45": "roof",
	"#272c2a": "rubber", "#9b9c8b": "steel"
}

var textures := {}
var paints := {}

func paint(color: Color) -> ShaderMaterial:
	if not paints.has(color):
		var result := ShaderMaterial.new()
		result.shader = PAINT_SHADER
		result.set_shader_parameter("paint", color)
		result.set_shader_parameter("patina", tile("paint"))
		paints[color] = result
	return paints[color]

func decorate(mat: StandardMaterial3D, color: Color) -> void:
	var kind: String = KINDS.get("#" + color.to_html(false), "")
	if kind.is_empty():
		return
	mat.albedo_texture = tile(kind)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = kind not in ["rubber", "steel", "wood"]
	var scale := 1.8 if kind in ["asphalt", "rubber", "steel"] else 0.78
	if kind == "grass":
		scale = 0.21
	mat.uv1_scale = Vector3.ONE * scale
	mat.roughness = 0.88
	if kind == "steel":
		mat.metallic = 0.45
		mat.roughness = 0.56

func tile(kind: String) -> ImageTexture:
	if textures.has(kind):
		return textures[kind]
	var noise := FastNoiseLite.new()
	noise.seed = 2526
	noise.frequency = 0.083
	noise.fractal_octaves = 3
	var cloud := noise.get_seamless_image(SIZE, SIZE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 442
	var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var n := cloud.get_pixel(x, y).r
			var grain := rng.randf()
			var tone := 0.70 + n * 0.24 + grain * 0.09
			match kind:
				"paint":
					var scratch := grain if posmod(y + x / 5, 37) == 0 else grain * 0.6
					image.set_pixel(x, y, Color(n, grain, scratch))
					continue
				"grass":
					tone = 0.57 + n * 0.42 + grain * 0.10
				"asphalt", "dirt":
					tone = 0.59 + n * 0.21 + grain * 0.26
				"boards", "wood":
					var streak := sin(TAU * (x * 19.0 / SIZE + n * 0.33))
					tone = 0.75 + streak * 0.065 + n * 0.20 + grain * 0.04
					if kind == "boards" and x % 32 < 2:
						tone *= 0.57
				"roof":
					tone = (0.68 + n * 0.16 + grain * 0.08) * (0.80 + 0.19 * cos(TAU * x / 16.0))
				"rubber":
					tone *= 0.69 if posmod(y + absi(x - 64) / 2, 16) < 3 else 1.0
				"steel":
					tone = 0.71 + n * 0.27 + grain * 0.10
			image.set_pixel(x, y, Color(tone, tone, tone))
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	textures[kind] = texture
	return texture
