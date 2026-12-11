extends Node2D
## Source: iakud/star-catcher 534c8ce, Creator 2.3.2. SOURCE_LICENSE.txt.
var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://source_config.json"))
var running := false
var score := 0
var timer := 0.0
var star_duration := 0.0
var player_x := 0.0
var player_y := 0.0
var x_speed := 0.0
var acc_left := false
var acc_right := false
var star_x := 0.0
var star_y := 0.0
var had_star := false
var star: Node2D
var star_pool: Array[Node2D] = []
var fx_pool: Array[Node2D] = []
var rng := RandomNumberGenerator.new()
var random_provider: Callable = func() -> float: return rng.randf()
var jump_elapsed := 0.0
var jump_initial_scale := 1.0
var jump_first_tick := false
var last_jump_cycle := 0
var audio_enabled := true

func _ready() -> void:
	ThemeDB.get_default_theme().default_font = load("res://fonts/NotoSansCJKsc-Regular.otf")
	rng.randomize()
	$BtnStart/Hit.pressed.connect(start_game)
	$Instruction_Control/Text.text = config.keyboardHint

func start_game() -> void:
	score = 0
	$score/Text.text = "Score: 0"
	running = true
	$BtnStart.position.x = 3000
	$GameOver.visible = false
	player_x = 0
	player_y = config.groundY
	x_speed = 0
	jump_elapsed = 0
	last_jump_cycle = 0
	jump_initial_scale = $Player.scale.y
	jump_first_tick = true
	$Player.position = Vector2(player_x,-player_y)
	spawn_star()

func spawn_star() -> void:
	star = star_pool.pop_back() if not star_pool.is_empty() else preload("res://Star.tscn").instantiate()
	add_child(star)
	if not had_star: star_x = (random_provider.call()-.5)*960
	star_y = float(config.groundY)+random_provider.call()*float(config.jumpHeight)+50
	star_x = (-1 if star_x >= 0 else 1)*random_provider.call()*480
	had_star = true
	star.position = Vector2(star_x,-star_y)
	star_duration = float(config.minStarDuration)+random_provider.call()*(float(config.maxStarDuration)-float(config.minStarDuration))
	timer = 0

func gain_score() -> void:
	score += 1
	$score/Text.text = "Score: "+str(score)
	var fx = fx_pool.pop_back() if not fx_pool.is_empty() else preload("res://ScoreFX.tscn").instantiate()
	add_child(fx)
	if not fx.done.is_connected(reclaim_fx): fx.done.connect(reclaim_fx)
	fx.position = Vector2(star_x,-star_y)
	fx.play()
	play_sound(config.scoreAudio)
	remove_child(star)
	star_pool.append(star)
	spawn_star()

func reclaim_fx(fx: Node2D) -> void:
	remove_child(fx)
	fx_pool.append(fx)

func game_over() -> void:
	running = false
	$GameOver.visible = true
	star.queue_free()
	$BtnStart.position.x = 0

func play_sound(path: String) -> void:
	if not audio_enabled: return
	var player := AudioStreamPlayer.new()
	player.stream = load(path)
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

func player_step(delta: float) -> void:
	if acc_left: x_speed -= float(config.accel)*delta
	elif acc_right: x_speed += float(config.accel)*delta
	if absf(x_speed) > float(config.maxMoveSpeed): x_speed = signf(x_speed)*float(config.maxMoveSpeed)
	player_x += x_speed*delta
	if player_x > 480:
		player_x = 480
		x_speed = 0
	elif player_x < -480:
		player_x = -480
		x_speed = 0
	$Player.position.x = player_x

func jump_step(delta: float) -> void:
	if jump_first_tick:
		jump_first_tick = false
	else:
		jump_elapsed += delta
	var squash: float = config.squashDuration
	var duration: float = config.jumpDuration
	var cycle := squash*3+duration*2
	var cycle_index := floori(jump_elapsed/cycle)
	if cycle_index > last_jump_cycle:
		play_sound(config.jumpAudio)
		last_jump_cycle = cycle_index
	var time := fmod(jump_elapsed,cycle)
	player_y = config.groundY
	var scale_y := 1.0
	if time < squash: scale_y = lerpf(jump_initial_scale if cycle_index == 0 else 1.0,.6,time/squash)
	elif time < squash*2: scale_y = lerpf(.6,1.2,(time-squash)/squash)
	elif time < squash*2+duration:
		var t := (time-squash*2)/duration
		player_y += float(config.jumpHeight)*(1-pow(1-t,3))
		scale_y = 1.2
	elif time < squash*3+duration:
		player_y += float(config.jumpHeight)
		scale_y = lerpf(1.2,1.0,(time-squash*2-duration)/squash)
	else:
		var t := (time-squash*3-duration)/duration
		player_y += float(config.jumpHeight)*(1-pow(t,3))
	$Player.position.y = -player_y
	$Player.scale = Vector2(1,scale_y)

func timer_step(delta: float) -> void:
	if not running: return
	if timer > star_duration:
		game_over()
		return
	timer += delta

func star_step() -> void:
	var dx := star_x-player_x
	var dy := star_y-(player_y+33.5)
	if sqrt(dx*dx+dy*dy) < float(config.pickRadius):
		gain_score()
		return
	star.modulate.a = (50+floor((1-timer/star_duration)*205))/255.0

func _process(delta: float) -> void:
	if running:
		timer_step(delta)
		if running:
			player_step(delta)
			jump_step(delta)
			star_step()
	if OS.has_feature("web"): JavaScriptBridge.eval("window.__port_state="+JSON.stringify(snapshot()),true)

func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		if event.keycode in [KEY_A,KEY_LEFT]:
			acc_left = event.pressed
			if event.pressed: acc_right = false
		elif event.keycode in [KEY_D,KEY_RIGHT]:
			acc_right = event.pressed
			if event.pressed: acc_left = false
	elif event.device != InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventScreenTouch or event is InputEventMouseButton:
			if event.pressed:
				acc_left = event.position.x < 480
				acc_right = not acc_left
			else:
				acc_left = false
				acc_right = false

func snapshot() -> Dictionary:
	return {"running":running,"score":score,"timer":timer,"duration":star_duration,"player":[player_x,player_y],"speed":x_speed,"star":[star_x,star_y],"game_over":$GameOver.visible}

func _exit_tree() -> void:
	for node in star_pool: node.free()
	for node in fx_pool: node.free()
