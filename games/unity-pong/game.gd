extends Node2D
## enessfk/pong-game 908c531: three modes and source collision callbacks.
const PX := 72.0
var layouts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://source_layouts.json"))
var mode := "Menu"
var screen: Node2D
var ball: RigidBody2D
var rackets: Array[CharacterBody2D] = []
var scores: Array[int] = [0,0]
var texts: Array[Label] = []
var collision_audio: AudioStreamPlayer
var ball_speed := 20.0
func _ready() -> void:
	ThemeDB.get_default_theme().default_font = preload("res://assets/LiberationSans.ttf")
	show_menu()
func clear_screen() -> void:
	if is_instance_valid(screen):
		remove_child(screen)
		screen.queue_free()
	screen = Node2D.new()
	add_child(screen)
	ball = null
	rackets.clear()
	texts.clear()
func button(value: String,center: Vector2,callback: Callable) -> void:
	var b := Button.new()
	b.position = center-Vector2(176.83,44.2)
	b.size = Vector2(353.66,88.4)
	b.text = value
	b.add_theme_font_size_override("font_size",32)
	b.pressed.connect(callback)
	screen.add_child(b)
func label(value: String,center: Vector2,size_value: int=40) -> Label:
	var text := Label.new()
	text.text = value
	text.position = center-Vector2(250,50)
	text.size = Vector2(500,100)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.add_theme_font_size_override("font_size",size_value)
	screen.add_child(text)
	return text
func background() -> void:
	var image := Sprite2D.new()
	image.texture = preload("res://assets/wp7347036.jpg")
	image.position = Vector2(640,360)
	image.scale = Vector2(.9420469,.775)*(PX/100)
	image.modulate = Color(.43137258,.43137258,.43137258)
	screen.add_child(image)
func show_menu() -> void:
	clear_screen()
	mode = "Menu"
	background()
	label("PONG GAME",Vector2(629,62),60)
	button("PLAY",Vector2(640,339),show_modes)
	button("QUIT",Vector2(640,410),func():
		if not OS.has_feature("web"): get_tree().quit())
func show_modes() -> void:
	clear_screen()
	mode = "Modes"
	background()
	label("PONG GAME",Vector2(629,62),60)
	button("1 Player",Vector2(640,284),start.bind("HumanVsAI"))
	button("2 Player",Vector2(640,397),start.bind("HumanVsHuman"))
	button("AI vs AI",Vector2(640,510),start.bind("AIvsAI"))
	button("BACK",Vector2(640,623),show_menu)
func shape_body(body: CollisionObject2D,entry: Dictionary) -> void:
	var collision := CollisionShape2D.new()
	var world: Array = entry.world
	if entry.collider.kind=="CircleCollider2D":
		collision.shape = CircleShape2D.new()
		collision.shape.radius = float(entry.collider.m_Radius)*maxf(absf(world[2]),absf(world[3]))*PX
	else:
		collision.shape = RectangleShape2D.new()
		collision.shape.size = Vector2(entry.collider.m_Size.x*absf(world[2]),entry.collider.m_Size.y*absf(world[3]))*PX
	body.add_child(collision)
	body.position = Vector2(640+float(world[0])*PX,360-float(world[1])*PX)
	body.set_meta("source_name",entry.name)
	var image := Sprite2D.new()
	image.texture = load("res://assets/"+("Ball.png" if entry.name=="Ball" else "Wall.png"))
	image.scale = Vector2(absf(world[2]),absf(world[3]))*(PX/4)
	if entry.name.ends_with("Wall"): image.modulate = Color.BLACK
	body.add_child(image)
func start(selected: String) -> void:
	clear_screen()
	mode = selected
	scores.assign([0,0])
	background()
	var material := PhysicsMaterial.new()
	material.bounce = 1
	material.friction = 0
	var entries: Array = layouts[mode].bodies
	for entry in entries:
		if entry.name.ends_with("Wall"):
			var wall := StaticBody2D.new()
			wall.physics_material_override = material
			shape_body(wall,entry)
			screen.add_child(wall)
	var ball_entry: Dictionary = entries.filter(func(e): return e.name=="Ball")[0]
	ball = RigidBody2D.new()
	ball.physics_material_override = material
	ball.gravity_scale = 0
	ball.linear_damp = 0
	ball.angular_damp = 0
	ball.mass = ball_entry.body.m_Mass
	ball.contact_monitor = true
	ball.max_contacts_reported = 8
	ball.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	shape_body(ball,ball_entry)
	screen.add_child(ball)
	ball_speed = float(ball_entry.moveSpeed)
	ball.linear_velocity = Vector2(1,-1)*ball_speed*PX
	ball.body_entered.connect(ball_collision)
	for name in ["LeftRacket","RightRacket"]:
		var entry: Dictionary = entries.filter(func(e): return e.name==name)[0]
		var racket = preload("res://paddle.gd").new()
		racket.ball = ball
		racket.ai = entry.get("ai",false)
		racket.speed = float(entry.moveSpeed)*PX
		racket.right = name=="RightRacket"
		shape_body(racket,entry)
		racket.set_meta("height",float(entry.world[3])*PX)
		screen.add_child(racket)
		rackets.append(racket)
	texts.append(label("0",Vector2(380,80),32))
	texts.append(label("0",Vector2(900,80),32))
	collision_audio = AudioStreamPlayer.new()
	collision_audio.stream = preload("res://assets/bat_hit_ball.wav")
	screen.add_child(collision_audio)
func ball_collision(body: Node) -> void:
	if not is_instance_valid(ball): return
	if DisplayServer.get_name()!="headless": collision_audio.play()
	var name: String = body.get_meta("source_name","")
	if name=="LeftWall": scores[1] += 1
	elif name=="RightWall": scores[0] += 1
	elif name in ["LeftRacket","RightRacket"]:
		var y: float = (ball.position.y-body.position.y)/float(body.get_meta("height"))
		ball.linear_velocity = Vector2(1 if name=="LeftRacket" else -1,y)*ball_speed*PX
	for i in 2: texts[i].text = str(scores[i])
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE: show_menu()
func snapshot() -> Dictionary:
	return {"mode":mode,"scores":scores,"ball":[ball.position.x,ball.position.y] if is_instance_valid(ball) else [],"rackets":rackets.map(func(r):return [r.position.x,r.position.y]),"velocity":[ball.linear_velocity.x,ball.linear_velocity.y] if is_instance_valid(ball) else []}
func _process(_delta: float) -> void:
	if OS.has_feature("web"): JavaScriptBridge.eval("window.__port_state="+JSON.stringify(snapshot()),true)
