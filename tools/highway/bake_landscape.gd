extends Node
## Offline deterministic scenery. Each section is independently frustum-culled.
const ROUTE := preload("res://scripts/ending/HighwayRoute.gd")
var rng := RandomNumberGenerator.new()
var batch := SurfaceTool.new()
var palette := StandardMaterial3D.new()
var asphalt := ShaderMaterial.new()
var landscape := Node3D.new()

func _ready() -> void:
	rng.seed = 410729
	landscape.name = "HighwayLandscape"
	palette.vertex_color_use_as_albedo = true
	palette.vertex_color_is_srgb = true
	palette.cull_mode = BaseMaterial3D.CULL_DISABLED
	palette.roughness = 0.95
	asphalt.shader = preload("res://scenes/ending/asphalt.gdshader")
	for start in range(-96, 961, 96):
		_begin(asphalt)
		for s in range(start, start + 96, 4):
			_strip(s, s + 4, -10.55, -1.35, 0.0, Color.WHITE)
			_strip(s, s + 4, 1.35, 10.55, 0.0, Color.WHITE)
		_store_mesh("Pavement_%d" % start)
		_begin(palette)
		for s in range(start, start + 96, 4):
			_strip(s,s+4,-115,115,-0.085,Color("#222b25"))
			for side: int in [-1,1]:
				for offset: float in [1.77,9.60]:
					_strip(s,s+4,offset*side-0.07,offset*side+0.07,0.019,Color("#c7c4a4"))
				if posmod(s,12) == 0:
					_strip(s,s+4,5.55*side-0.085,5.55*side+0.085,0.024,Color("#dbd6b8"))
				_rail(s, side * 0.93)
				if posmod(s, 8) == 0:
					_post(s,side*0.93,0.67,0.085,Color("#68737a"))
				if posmod(s, 24) == 0:
					_post(s,side*11.65,1.02,0.105,Color("#bcbfb4"))
					var p := ROUTE.point(s,side*11.65,0.80)
					_quad(p+Vector3(-0.105,0,0.115),p+Vector3(0.105,0,0.115),p+Vector3(0.105,0.15,0.115),p+Vector3(-0.105,0.15,0.115),Color("#f3be78"))
		for side: int in [-1,1]:
			for tree in range(86):
				var s := rng.randf_range(start,start+96)
				var offset := side * (rng.randf_range(14.5,27) if tree < 28 else rng.randf_range(25,87))
				_tree(ROUTE.point(s,offset,-0.12),rng.randf_range(17.0,36.5))
			for shrub in range(38):
				var base := ROUTE.point(rng.randf_range(start,start+96),side*rng.randf_range(13.4,33.0),-0.15)
				_crown(base,rng.randf_range(1.2,3.0),rng.randf_range(1.6,4.6),Color("#111a18"))
		_store_mesh("Verge_%d" % start)
	var packed := PackedScene.new()
	if packed.pack(landscape) != OK or ResourceSaver.save(packed,"res://scenes/ending/HighwayLandscape.scn",ResourceSaver.FLAG_COMPRESS) != OK:
		get_tree().quit(1)
		return
	landscape.free()
	print("HIGHWAY_BAKED")
	get_tree().quit()

func _begin(material: Material) -> void:
	batch = SurfaceTool.new()
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	batch.set_material(material)

func _store_mesh(label: String) -> void:
	batch.index()
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = batch.commit()
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	landscape.add_child(instance)
	instance.owner = landscape

func _tri(a: Vector3,b: Vector3,c: Vector3,color: Color) -> void:
	var n := (b-a).cross(c-a).normalized()
	for v: Vector3 in [a,c,b]:
		batch.set_normal(n)
		batch.set_color(color)
		batch.add_vertex(v)

func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,color: Color) -> void:
	_tri(a,b,c,color)
	_tri(a,c,d,color)

func _strip(s: float,end: float,left: float,right: float,h: float,color: Color) -> void:
	_quad(ROUTE.point(s,left,h),ROUTE.point(s,right,h),ROUTE.point(end,right,h),ROUTE.point(end,left,h),color)

func _rail(s: float, offset: float) -> void:
	for band in range(2):
		var lower := Vector2(offset, 0.47 + band * 0.115)
		var upper := Vector2(offset, lower.y + 0.115)
		if band == 0:
			upper.x += signf(offset)*0.08
		else:
			lower.x += signf(offset)*0.08
		_quad(ROUTE.point(s,lower.x,lower.y), ROUTE.point(s+4,lower.x,lower.y), ROUTE.point(s+4,upper.x,upper.y), ROUTE.point(s,upper.x,upper.y),Color("#98a2a7") if band == 1 else Color("#687681"))

func _post(s: float, offset: float, height: float, radius: float, color: Color) -> void:
	_frustum(ROUTE.point(s,offset,-0.07), height, radius, radius*0.85, 4, PI/4,color)

func _frustum(base: Vector3, h: float, r: float, top: float, sides: int, rot: float, color: Color) -> void:
	for i in range(sides):
		var a := TAU*i/sides+rot
		var b := TAU*(i+1)/sides+rot
		var v := Vector3(cos(a),0,sin(a))
		var w := Vector3(cos(b),0,sin(b))
		var ceiling := base + Vector3.UP*h
		var tone := color.darkened(0.035*(i%3))
		if top == 0.0:
			_tri(base+v*r,ceiling,base+w*r,tone)
		else:
			_quad(base+v*r,ceiling+v*top,ceiling+w*top,base+w*r,tone)
			_tri(ceiling,ceiling+w*top,ceiling+v*top,tone)

func _tree(base: Vector3,h: float) -> void:
	var rot := rng.randf()*TAU
	var tone := Color("#090f10").lerp(Color("#192521"),rng.randf())
	_frustum(base,h*0.70,h*0.018,h*0.010,5,rot,Color("#211e1c"))
	if rng.randf() < 0.28:
		var center := base+Vector3.UP*h*0.43
		_crown(center,h*0.26,h*0.60,tone)
		_crown(center+Vector3(cos(rot),0.25,sin(rot))*h*0.17,h*0.21,h*0.46,tone.lightened(0.025))
		return
	var spread := rng.randf_range(0.14,0.22)*h
	for tier in range(3):
		_frustum(base+Vector3.UP*h*(0.13+tier*0.22),h*(0.50-tier*0.035),spread*(1.0-tier*0.23),0,6,rot+tier*0.38,tone.lightened(tier*0.006))

func _crown(base: Vector3, radius: float, height: float, color: Color) -> void:
	var rot := rng.randf()*TAU
	var points := PackedVector3Array()
	for i in range(7):
		var angle := rot+TAU*i/7.0
		var spread := radius*rng.randf_range(0.78,1.15)
		points.append(base+Vector3(spread*cos(angle),height*rng.randf_range(0.30,0.55),spread*sin(angle)))
	var top := base+Vector3(radius*0.15,height,-radius*0.13)
	for i in range(7):
		var next := (i+1)%7
		_tri(points[i],top,points[next],color.lightened(0.012*(i%3)))
		_tri(points[next],base,points[i],color.darkened(0.07*(i%3)))
