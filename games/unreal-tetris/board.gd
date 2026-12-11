extends RefCounted
## Source: Marron510/UnrealTetris 65a85b8. See SOURCE_LICENSE.txt.
var shapes: Array = JSON.parse_string(FileAccess.get_file_as_string("res://shapes.json"))
var width := 10
var height := 20
var grid: Array = []
var shape_type := 0
var rotation_index := 0
var current := Vector2i(5,19)
var fall_timer := 0.0
var visible_blocks := false
var rng := RandomNumberGenerator.new()
var random_shape: Callable = func() -> int: return rng.randi_range(0,6)
var scalar := PackedFloat32Array([0])
func f32(value: float) -> float:
	scalar[0] = value
	return scalar[0]
func _init() -> void:
	for x in width:
		var column: Array = []
		column.resize(height)
		column.fill(false)
		grid.append(column)
func spawn() -> void:
	shape_type = random_shape.call()
	rotation_index = 0
	current = Vector2i(width/2,height-1)
func blocks(rotation_value := -1) -> Array:
	return shapes[shape_type][rotation_index if rotation_value < 0 else rotation_value]
func can_move(point: Vector2i, offsets: Array) -> bool:
	for offset in offsets:
		var p := point+Vector2i(offset[0],offset[1])
		if p.x < 0 or p.x >= width or p.y < 0 or p.y >= height or grid[p.x][p.y]: return false
	return true
func lock_shape() -> void:
	for offset in blocks():
		var p := current+Vector2i(offset[0],offset[1])
		if p.x >= 0 and p.x < width and p.y >= 0 and p.y < height: grid[p.x][p.y] = true
	clear_full_lines()
	spawn()
	visible_blocks = true
func clear_full_lines() -> void:
	var y := 0
	while y < height:
		var full := true
		for x in width:
			if not grid[x][y]: full = false
		if full:
			for row in range(y,height-1):
				for x in width: grid[x][row] = grid[x][row+1]
			for x in width: grid[x][height-1] = false
		else: y += 1
func action(value: String) -> void:
	match value:
		"L","R":
			var point := current+Vector2i(-1 if value == "L" else 1,0)
			if can_move(point,blocks()): current = point
		"D":
			var point := current+Vector2i(0,-1)
			if can_move(point,blocks()): current = point
			else: lock_shape()
		"Q":
			var next: int = (rotation_index+1)%shapes[shape_type].size()
			if can_move(current,blocks(next)): rotation_index = next
	visible_blocks = true
func tick(delta: float) -> bool:
	fall_timer = f32(fall_timer+f32(delta))
	if fall_timer >= .5:
		action("D")
		fall_timer = 0
		return true
	return false
func snapshot() -> Dictionary:
	var occupied: Array = []
	for x in width:
		for y in height:
			if grid[x][y]: occupied.append([x,y])
	return {"type":shape_type,"rotation":rotation_index,"position":[current.x,current.y],"occupied":occupied}
