extends Node3D
var board = preload("res://board.gd").new()
var pieces: Node3D
var source_config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://asset_config.json"))
var colors: Array[Color] = []
func _ready() -> void:
	board.rng.randomize()
	board.spawn()
	for rgba in source_config.material_linear_rgba:
		colors.append(Color(rgba[0],rgba[1],rgba[2],rgba[3]).linear_to_srgb())
	var camera := Camera3D.new()
	add_child(camera)
	# The serialized level PlayerStart has yaw 180; it also rotates the
	# spring arm. UE cm (X,Y,Z) map to Godot m (Y,Z,-X)/100.
	var source_camera: Array = source_config.camera_local_meters
	camera.position = Vector3(source_camera[0],source_camera[1],source_camera[2])
	# Frame the complete board, including its bottom wall. The source-local
	# camera height alone cropped the lower rows in the standalone viewport.
	camera.position.y = (board.height-2)*.25
	camera.fov = 58.7155
	camera.current = true
	var light := DirectionalLight3D.new()
	add_child(light)
	light.rotation_degrees = Vector3(-40,-30,0)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(.12,.15,.2)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color.WHITE
	environment.environment.ambient_light_energy = .5
	add_child(environment)
	var walls := Node3D.new()
	add_child(walls)
	for y in board.height:
		cube(walls,Vector2i(-1,y),Color(.35,.35,.38))
		cube(walls,Vector2i(board.width,y),Color(.35,.35,.38))
	for x in range(-1,board.width+1): cube(walls,Vector2i(x,-1),Color(.35,.35,.38))
	pieces = Node3D.new()
	add_child(pieces)
func cube(parent: Node3D, point: Vector2i, color: Color) -> void:
	var block := MeshInstance3D.new()
	block.mesh = BoxMesh.new()
	block.mesh.size = Vector3.ONE*.5
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = .8
	block.material_override = material
	block.position = Vector3(point.x*.5,point.y*.5,0)
	parent.add_child(block)
func rebuild() -> void:
	for child in pieces.get_children():
		pieces.remove_child(child)
		child.queue_free()
	if not board.visible_blocks: return
	for p in board.snapshot().occupied: cube(pieces,Vector2i(p[0],p[1]),Color(.65,.65,.68))
	for p in board.blocks(): cube(pieces,board.current+Vector2i(p[0],p[1]),colors[board.shape_type])
func _process(delta: float) -> void:
	if board.tick(delta): rebuild()
	if OS.has_feature("web"): JavaScriptBridge.eval("window.__port_state="+JSON.stringify(board.snapshot()),true)
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_A: board.action("L")
			KEY_D: board.action("R")
			KEY_S: board.action("D")
			KEY_Q: board.action("Q")
		rebuild()
