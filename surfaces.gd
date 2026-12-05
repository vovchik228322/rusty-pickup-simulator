extends RefCounted

const PAINT_SHADER := preload("res://assets/worn_paint.gdshader")
const SIZE := 128
const KINDS := {
	"#747d4e": "grass", "#4c5151": "asphalt", "#827966": "dirt",
	"#a78d60": "dirt", "#a39476": "dirt", "#797873": "concrete",
	"#726153": "boards", "#82745e": "boards", "#927657": "wood",
	"#916b48": "wood", "#a18157": "wood", "#353837": "roof", "#474b45": "roof",
	# steel, machined aluminium and cast engine iron
	"#aab0a6": "steel", "#565c57": "steel", "#956347": "steel",
	"#272c2a": "rubber", "#9b9c8b": "steel"
}

const FINISHES := {
	"boards": [preload("res://assets/materials/timber.jpg"), preload("res://assets/materials/timber_n.png")],

	"wood": [preload("res://assets/materials/timber.jpg"), preload("res://assets/materials/timber_n.png")],

	"grass": [preload("res://assets/materials/pasture.jpg"), preload("res://assets/materials/pasture_n.png")],

	"asphalt": [preload("res://assets/materials/asphalt.jpg"), preload("res://assets/materials/asphalt_n.png")],

	"concrete": [preload("res://assets/materials/concrete.jpg"), preload("res://assets/materials/concrete_n.png")],
}
var textures := {}
var paints := {}

var tyres := {}
var glazing := {}
var meadow_material: ShaderMaterial

func dress_tyre(node: MeshInstance3D, radius: float) -> void:
	if not tyres.has(radius):
		var tyre := ShaderMaterial.new()
		tyre.shader = preload("res://assets/sidewall.gdshader")
		tyre.set_shader_parameter("tyre_radius",radius)
		tyre.set_shader_parameter("stamp",preload("res://assets/materials/tyre_stamp.png"))
		tyre.set_shader_parameter("rubber_grain",preload("res://assets/materials/enamel_wear.png"))
		tyres[radius] = tyre
	for i in node.mesh.get_surface_count():
		if node.mesh.surface_get_material(i).resource_name == "Tyre rubber":
			node.set_surface_override_material(i,tyres[radius])

func glass(closed: bool, cut := false) -> ShaderMaterial:
	var key := int(closed) + 2*int(cut)
	if not glazing.has(key):
		var coating := ShaderMaterial.new()
		coating.shader = preload("res://assets/glazing.gdshader")
		coating.set_shader_parameter("closed_sheet",closed)
		coating.set_shader_parameter("cut_edges",cut)
		glazing[key] = coating
	return glazing[key]

func meadow() -> ShaderMaterial:
	if not meadow_material:
		meadow_material = ShaderMaterial.new()
		meadow_material.shader = preload("res://assets/meadow.gdshader")
		meadow_material.set_shader_parameter("turf",FINISHES.grass[0])
		meadow_material.set_shader_parameter("turf_normal",FINISHES.grass[1])
		meadow_material.set_shader_parameter("soil_normal",preload("res://assets/materials/field_soil_n.png"))
		meadow_material.set_shader_parameter("response",preload("res://assets/materials/surface_response.jpg"))
		meadow_material.set_shader_parameter("soil",preload("res://assets/materials/field_soil.jpg"))
		meadow_material.set_shader_parameter("variation",preload("res://assets/materials/cloud_layers.jpg"))
	return meadow_material

func paint(color: Color) -> ShaderMaterial:
	if not paints.has(color):
		var result := ShaderMaterial.new()
		result.shader = PAINT_SHADER
		result.set_shader_parameter("paint", color)
		result.set_shader_parameter("wear", 0.35 if color.g > color.r else 1.0)
		result.set_shader_parameter("patina", preload("res://assets/materials/enamel_wear.png"))
		paints[color] = result
	return paints[color]

func decorate(mat: StandardMaterial3D, color: Color) -> void:
	var kind: String = KINDS.get("#" + color.to_html(false), "")
	if color==Color("#913f34"):
		mat.metallic=0.44
		mat.roughness=0.30
	if kind.is_empty():
		return
	if FINISHES.has(kind):
		mat.albedo_texture = FINISHES[kind][0]
		mat.normal_enabled = true
		mat.normal_texture = FINISHES[kind][1]
		mat.normal_scale = 0.68
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	else:
		mat.albedo_texture = tile(kind)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = kind not in ["rubber", "steel", "wood"]
	var scale := 1.8 if kind in ["asphalt", "rubber", "steel"] else 0.78
	if kind == "grass":
		scale = 0.21
	mat.uv1_scale = Vector3.ONE * scale
	mat.roughness = 0.88
	if kind in ["boards","wood"]:
		mat.roughness=1.0
		mat.roughness_texture=preload("res://assets/materials/surface_response.jpg")
		mat.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	if kind == "steel":
		mat.metallic = 0.72
		mat.roughness = 0.29
		if color==Color("#565c57"):
			mat.metallic=0.54
			mat.roughness=0.67
		elif color==Color("#956347"):
			mat.metallic=0.58
			mat.roughness=0.55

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
