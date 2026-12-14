# godot --headless --script tools/materials/relief.gd
extends SceneTree
const Hills:=preload("res://highlands.gd")

func _initialize() -> void:
	# Two metres per texel, -16..35 m encoded in steps of 20 cm.
	var size:=Hills.HALF_MAP
	var map:=Image.create(size,size,false,Image.FORMAT_L8)
	for y in size:
		for x in size:
			var height:=Hills.height(Vector3(2*x+1-size,0,2*y+1-size))
			var level:=roundf((height+16.0)*5.0)/255.0
			map.set_pixel(x,y,Color(level,level,level))
	quit(map.save_png("res://assets/materials/relief.png"))
