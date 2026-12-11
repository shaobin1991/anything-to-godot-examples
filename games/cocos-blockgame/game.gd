extends Node2D
## josue-lopes/BlockGame e380a5e, original rules and geometry. SOURCE_LICENSE.txt.
const INITIAL := [[[-1,0],[1,0],[2,0]],[[-1,0],[1,0],[1,-1]],[[1,0],[-1,0],[-1,-1]],[[1,0],[0,-1],[1,-1]],[[1,0],[0,-1],[-1,-1]],[[-1,0],[0,-1],[1,-1]],[[-1,0],[0,-1],[1,0]]]
const ROTATION_TYPES := [[-1,-1],[1,0],[0,1],[-1,-1],[0,1],[1,0],[-1,-1]]
const COLORS := [Color.CYAN,Color.BLUE,Color(1,127.0/255,0),Color.YELLOW,Color.GREEN,Color.RED,Color.MAGENTA]
var offsets: Array = INITIAL.duplicate(true)
var rotations: Array[int] = [1,1,1,1,1,1,1]
var grid: Array[int] = []
var counter := 0
var piece := 0
var position_cell := Vector2i(4,15)
var timer := 0.0
var fast := false
var selection_tape: Array = []
var rng := RandomNumberGenerator.new()
func _ready() -> void:
	grid.resize(200)
	grid.fill(-1)
	rng.randomize()
	spawn()
func f32(value: float) -> float:
	return PackedFloat32Array([value])[0]
func spawn() -> void:
	piece = int(selection_tape.pop_front()) if not selection_tape.is_empty() else rng.randi_range(0,6)
	position_cell = Vector2i(4,15)
func blocks() -> Array[Vector2i]:
	var values: Array[Vector2i] = [position_cell]
	for point in offsets[piece]: values.append(position_cell+Vector2i(point[0],point[1]))
	return values
func can_move(target: Vector2i) -> bool:
	var points: Array[Vector2i] = [target]
	for point in offsets[piece]: points.append(target+Vector2i(point[0],point[1]))
	for point in points:
		if point.x<0 or point.x>=10 or point.y<0: return false
		if point.y>=20: return false # Source reads outside its vector here; no defined rule to reproduce.
		if grid[point.y*10+point.x]>=0: return false
	return true
func move_piece(direction: int) -> void:
	var target := position_cell+Vector2i(direction,0)
	if can_move(target): position_cell = target
func rotate_piece() -> void:
	if piece==3: return
	var before: Array = offsets[piece].duplicate(true)
	for point in offsets[piece]:
		var x: int = point[0]
		var y: int = point[1]
		if x==0 or y==0:
			point[0] = y
			point[1] = -x if x!=0 else x
		else:
			for axis in 2:
				var mode: int = ROTATION_TYPES[piece][axis]
				if (mode==0 and rotations[piece]%2==0) or (mode==1 and rotations[piece]%2!=0): point[axis] *= -1
	rotations[piece] = rotations[piece]%4+1
	if not can_move(position_cell): offsets[piece] = before
func set_tile(x: int,y: int,value: int) -> void:
	grid[y*10+x] = value
	counter += 1 if value>=0 else -1
func clear_lines() -> void:
	if counter<10: return
	var total := 0
	var row_count := 0
	var rows: Array[int] = []
	for i in 200:
		if grid[i]>=0:
			total += 1
			row_count += 1
			if row_count==10:
				var y: int = i/10
				for x in 10: set_tile(x,y,-1)
				total -= 10
				rows.append(y)
		if total==counter:
			rows.reverse()
			for row in rows:
				for index in range((row+1)*10,200):
					grid[index-10] = grid[index]
					grid[index] = -1
			return
		if (i+1)%10==0: row_count = 0
func lock_piece() -> void:
	for point in blocks(): set_tile(point.x,point.y,piece)
	var over := false
	for x in 10:
		if grid[150+x]>=0: over = true
	if over:
		grid.fill(-1)
		counter = 0
	else: clear_lines()
	spawn()
func tick(delta: float) -> void:
	timer = f32(timer+f32(delta))
	if timer>=2 or (fast and timer>=f32(2.0/10)):
		var target := position_cell+Vector2i(0,-1)
		if can_move(target): position_cell = target
		else: lock_piece()
		timer = 0
func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		if event.keycode==KEY_DOWN: fast = event.pressed
		if event.pressed:
			match event.keycode:
				KEY_LEFT: move_piece(-1)
				KEY_RIGHT: move_piece(1)
				KEY_UP: rotate_piece()
		queue_redraw()
func _process(delta: float) -> void:
	tick(delta)
	queue_redraw()
	if OS.has_feature("web"): JavaScriptBridge.eval("window.__port_state="+JSON.stringify(snapshot()),true)
func snapshot() -> Dictionary:
	return {"piece":piece,"position":[position_cell.x,position_cell.y],"rotations":rotations,"offsets":offsets,"grid":grid,"counter":counter,"timer":timer,"fast":fast}
func _draw() -> void:
	if grid.is_empty(): return
	for row in 20:
		for col in 10:
			var value: int = grid[row*10+col]
			var area := Rect2(250+col*40,640-(row+1)*40,40,40)
			draw_rect(area,COLORS[value] if value>=0 else Color.WHITE,value>=0,2)
	for point in blocks(): draw_rect(Rect2(250+point.x*40,640-(point.y+1)*40,40,40),COLORS[piece])
