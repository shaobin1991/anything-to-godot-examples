extends Node3D

# Rules and serialized values: the pinned upstream GameManager.ts and airplane.scene.
# Movement is evaluated at 60 Hz because the source increments positions per frame.
const PLANES = [preload("res://actors/plane01.tscn"), preload("res://actors/plane02.tscn"), preload("res://actors/plane03.tscn")]
var player: Node3D
var actors: Array[Dictionary] = []
var pools: Dictionary = {}
var started := false
var shooting := false
var page := "menu"
var score := 0
var life := 5
var weapon := 1
var mode := 1
var shoot_elapsed := 0.1
var enemy_elapsed := 0.0
var mode_elapsed := 0.0
var fired := 0
var hits := 0
var hud: Label
var menu: Control
var over: Control
var final_score: Label
var health: ProgressBar
var backgrounds: Array[Node3D] = []
var sounds: Dictionary = {}
var publish_elapsed := 0.0

func _ready() -> void:
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 90
	camera.position = Vector3(0, 65, 0)
	camera.rotation_degrees.x = -90
	add_child(camera)
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("10152d")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.ambient_light_energy = 0.85
	env.environment = environment
	add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-60, -25, 0)
	light.light_energy = 1.1
	add_child(light)
	for i in 2:
		var bg := MeshInstance3D.new()
		var mesh := PlaneMesh.new()
		mesh.size = Vector2(60, 90)
		bg.mesh = mesh
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = load("res://assets/texture/bg0%d.png" % (i + 1))
		bg.material_override = mat
		bg.position = Vector3(0, -20, -90 * i)
		add_child(bg)
		backgrounds.append(bg)
	player = plane(0)
	player.position = Vector3(0, 0, 15)
	add_child(player)
	for key in ["bgm", "bullet1", "bullet2", "button", "enemy", "player"]:
		var audio := AudioStreamPlayer.new()
		var folder := "music" if key == "bgm" else "sound"
		audio.stream = load("res://assets/audio/%s/%s.mp3" % [folder, key])
		audio.volume_db = -12 if key == "bgm" else -7
		add_child(audio)
		sounds[key] = audio
	sounds.bgm.finished.connect(func(): sounds.bgm.play())
	sounds.bgm.play()
	make_ui()
	publish()

func plane(index: int) -> Node3D:
	var node: Node3D = PLANES[index].instantiate()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/model/plane0%d/plane0%d.jpg" % [index + 1, index + 1])
	mat.roughness = 0.8
	apply_material(node, mat)
	return node

func _exit_tree() -> void:
	for audio in sounds.values():
		audio.stop()
		audio.stream = null

func apply_material(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		node.material_override = mat
	for child in node.get_children():
		apply_material(child, mat)

func image(parent: Node, file: String, rect: Rect2) -> TextureRect:
	var view := TextureRect.new()
	view.texture = load("res://assets/" + file)
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.position = rect.position
	view.size = rect.size
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(view)
	return view

func label(parent: Node, text: String, rect: Rect2, size_px: int = 34) -> Label:
	var view := Label.new()
	view.text = text
	view.position = rect.position
	view.size = rect.size
	view.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	view.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	view.add_theme_font_size_override("font_size", size_px)
	view.add_theme_color_override("font_shadow_color", Color.BLACK)
	view.add_theme_constant_override("shadow_offset_y", 3)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(view)
	return view

func make_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	# Match the source's authored 720 x 1280 portrait UI coordinates.
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	menu = Control.new()
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(menu)
	image(menu, "texture/logo.png", Rect2(72, 210, 576, 214))
	label(menu, "Tap to start", Rect2(100, 970, 520, 80), 38)
	image(root, "texture/fightBoxScore.png", Rect2(20, 28, 224, 66))
	image(root, "texture/fightIconGold.png", Rect2(22, 30, 61, 61))
	hud = label(root, "0", Rect2(86, 28, 152, 66))
	health = ProgressBar.new()
	health.position = Vector2(540, 46)
	health.size = Vector2(150, 18)
	health.max_value = 5
	health.value = 5
	health.show_percentage = false
	health.visible = false
	root.add_child(health)
	over = Control.new()
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(over)
	image(over, "effect/uiAni/fightBoxSettlement.png", Rect2(60, 260, 600, 620))
	label(over, "Score", Rect2(110, 355, 500, 70), 44)
	final_score = label(over, "0", Rect2(110, 465, 500, 100), 60)
	for i in 2:
		var button := Button.new()
		button.position = Vector2(174, 710 + i * 135)
		button.size = Vector2(373, 105)
		button.text = "Play again" if i == 0 else "Main menu"
		button.add_theme_font_size_override("font_size", 36)
		var style := StyleBoxTexture.new()
		style.texture = load("res://assets/texture/fightBtn01.png")
		for state in ["normal", "hover", "pressed", "focus"]:
			button.add_theme_stylebox_override(state, style)
		button.pressed.connect(restart if i == 0 else return_main)
		over.add_child(button)
	over.hide()

func _unhandled_input(event: InputEvent) -> void:
	if page == "over":
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		press(event.pressed)
	elif event is InputEventScreenTouch:
		press(event.pressed)
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		drag(event.relative)
	elif event is InputEventScreenDrag:
		drag(event.relative)

func press(down: bool) -> void:
	if not down:
		shooting = false
	elif started:
		shooting = true
	elif page == "menu":
		start_game()

func drag(delta: Vector2) -> void:
	if started:
		player.position.x += delta.x * 0.05
		player.position.z += delta.y * 0.05 # Godot screen Y is downward; Cocos touch Y is upward.

func start_game() -> void:
	started = true
	page = "game"
	score = 0
	life = 5
	mode_elapsed = 0
	player.show()
	menu.hide()
	over.hide()
	health.hide()
	sounds.button.play()

func reset_round() -> void:
	for actor in actors.duplicate():
		recycle(actor)
	shoot_elapsed = 0
	enemy_elapsed = 0
	mode_elapsed = 0
	mode = 1
	weapon = 1
	shooting = false
	player.position = Vector3(0, 0, 15)

func restart() -> void:
	reset_round()
	start_game()

func return_main() -> void:
	reset_round()
	started = false
	page = "menu"
	score = 0
	life = 5
	player.show()
	menu.show()
	over.hide()
	health.hide()
	sounds.button.play()

func die() -> void:
	started = false
	shooting = false
	page = "over"
	burst(player.position)
	player.hide()
	sounds.player.play()
	final_score.text = str(score)
	over.show()
	for actor in actors.duplicate():
		if actor.kind != "effect":
			recycle(actor)

func acquire(kind: String, type: int = 0) -> Dictionary:
	var key := kind + str(type)
	var actor: Dictionary
	if pools.has(key) and not pools[key].is_empty():
		actor = pools[key].pop_back()
	else:
		var node: Node3D
		if kind == "enemy":
			node = plane(type)
		else:
			node = Sprite3D.new()
			node.rotation_degrees.x = -90
			node.pixel_size = 0.06
			node.no_depth_test = false
			if kind == "bullet":
				node.texture = load("res://assets/effect/bullet/bullet0%d.png" % type)
			elif kind == "prop":
				node.texture = load("res://assets/model/fightIconBullet/fightIconBullet0%d.png" % type)
			else:
				node.texture = load("res://assets/effect/explode/flarecore04.png")
				node.pixel_size = 0.14
		add_child(node)
		actor = {"node": node, "kind": kind, "type": type, "key": key, "clock": 0.0, "x_speed": 0.3}
	actor.node.show()
	if actor.node is Sprite3D:
		actor.node.modulate = Color.WHITE
	actor["age"] = 0.0
	actors.append(actor)
	return actor

func recycle(actor: Dictionary) -> void:
	if not actors.has(actor):
		return
	actors.erase(actor)
	actor.node.hide()
	if not pools.has(actor.key):
		pools[actor.key] = []
	pools[actor.key].append(actor)

func enemy(type: int, pos: Vector3, shoots: bool = true) -> Dictionary:
	var actor := acquire("enemy", type)
	actor.node.position = pos
	actor["shoots"] = shoots
	actor["speed"] = 0.5 if type == 1 else 0.7
	return actor

func bullet(pos: Vector3, hostile: bool = false, direction: int = 0) -> Dictionary:
	var type: int = 2 if hostile else [1, 3, 5][weapon - 1]
	var actor := acquire("bullet", type)
	actor.node.position = pos
	actor["hostile"] = hostile
	actor["direction"] = direction
	fired += 1
	return actor

func shoot() -> void:
	var pos := player.position + Vector3(0, 0, -7)
	if weapon == 1:
		bullet(pos)
	elif weapon == 2:
		bullet(pos + Vector3(-2.5, 0, 0))
		bullet(pos + Vector3(2.5, 0, 0))
	else:
		bullet(pos)
		bullet(pos + Vector3(-4, 0, 0), false, -1)
		bullet(pos + Vector3(4, 0, 0), false, 1)
	sounds["bullet%d" % (weapon % 2 + 1)].play()

func formation(type: int) -> void:
	if type == 1:
		for x in [-20, -10, 0, 10, 20]:
			enemy(1, Vector3(x, 0, -50), false)
	else:
		for i in 7:
			enemy(2, Vector3(-21 + i * 7, 0, -45 - absi(i - 3) * 5), false)

func spawn_wave() -> void:
	var choice := randi_range(1, mini(mode, 3))
	if choice > 1:
		formation(choice - 1)
	else:
		enemy(randi_range(1, 2), Vector3(randi_range(-25, 25), 0, -50))

func spawn_prop() -> void:
	# Preserve upstream's duplicate H branch: random selection never creates S.
	var type := 2 if randi_range(1, 3) == 2 else 1
	var actor := acquire("prop", type)
	actor.node.position = Vector3(15, 0, -50)

func burst(pos: Vector3) -> void:
	var actor := acquire("effect")
	actor.node.position = pos + Vector3(0, 1, 0)

func damage() -> void:
	life -= 1
	hits += 1
	health.value = life
	health.show()
	if life <= 0:
		die()

func overlap(a: Vector3, b: Vector3, half: Vector2) -> bool:
	return absf(a.x - b.x) <= half.x and absf(a.z - b.z) <= half.y

func _physics_process(dt: float) -> void:
	for bg in backgrounds:
		bg.position.z += 10 * dt
		if bg.position.z > 90:
			bg.position.z -= 180
	if started:
		shoot_elapsed += dt
		enemy_elapsed += dt
		mode_elapsed += dt
		if shooting and shoot_elapsed > 0.1:
			shoot_elapsed = 0
			shoot()
		var interval := 1.0 if mode == 1 else (3.0 if mode == 2 else 2.0)
		if enemy_elapsed > interval:
			enemy_elapsed = 0
			spawn_wave()
		if mode_elapsed >= 10:
			mode_elapsed -= 10
			mode += 1
			spawn_prop()
	for actor in actors.duplicate():
		if not actors.has(actor):
			continue
		var node: Node3D = actor.node
		actor.age += dt
		if actor.kind == "effect":
			node.scale = Vector3.ONE * (0.5 + actor.age * 5)
			node.modulate.a = maxf(0, 1 - actor.age * 2)
			if actor.age > 0.5:
				recycle(actor)
			continue
		if not started:
			continue
		if actor.kind == "enemy":
			node.position.z += actor.speed
			if actor.shoots:
				actor.clock += dt
				if actor.clock > 0.5:
					actor.clock = 0.0
					bullet(node.position + Vector3(0, 0, 6), true)
			var half := Vector2(7.25, 8) if actor.type == 1 else Vector2(7.15, 6)
			var center := node.position + Vector3(0, 0, 0.7 if actor.type == 1 else 0)
			if overlap(center, player.position, half):
				burst(node.position)
				recycle(actor)
				score += 1
				sounds.enemy.play()
				damage()
		elif actor.kind == "bullet":
			node.position.z += 1 if actor.hostile else -1
			node.position.x += actor.direction * 0.2
			if actor.hostile:
				if overlap(node.position, player.position, Vector2(5.75, 5.9)):
					recycle(actor)
					damage()
			else:
				for other in actors.duplicate():
					if other.kind == "enemy":
						var bullet_half := Vector2(0.25, 0.9) if actor.type == 1 else (Vector2(0.65, 0.65) if actor.type == 3 else Vector2.ONE)
						var half := (Vector2(1.75, 3) if other.type == 1 else Vector2(1.65, 1)) + bullet_half
						var center: Vector3 = other.node.position + Vector3(0, 0, 0.7 if other.type == 1 else 0)
						if overlap(node.position, center, half):
							burst(other.node.position)
							recycle(other)
							recycle(actor)
							score += 1
							sounds.enemy.play()
							break
		elif actor.kind == "prop":
			if node.position.x >= 15:
				actor.x_speed = -0.3
			elif node.position.x <= -15:
				actor.x_speed = 0.3
			node.position += Vector3(actor.x_speed, 0, 0.3)
			if overlap(node.position, player.position, Vector2(9, 6.5)):
				weapon = actor.type
				recycle(actor)
		if node.position.z > 50 or (actor.kind == "bullet" and not actor.hostile and node.position.z < -50):
			recycle(actor)
	hud.text = str(score)
	publish_elapsed += dt
	if publish_elapsed > 0.15:
		publish_elapsed = 0
		publish()

func snapshot() -> Dictionary:
	var enemies := 0
	var bullets := 0
	for actor in actors:
		if actor.kind == "enemy": enemies += 1
		if actor.kind == "bullet": bullets += 1
	return {"page": page, "started": started, "shooting": shooting, "score": score, "life": life, "weapon": weapon, "mode": mode, "fired": fired, "hits": hits, "enemies": enemies, "bullets": bullets, "player": [player.position.x, player.position.z]}

func publish() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__port_state=" + JSON.stringify(snapshot()), true)
