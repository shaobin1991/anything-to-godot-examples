extends RefCounted
## Adapted from dzzhyk/2048_Game-Cocos2d-x 136e44d, see SOURCE_LICENSE.txt.
## Rows follow Cocos coordinates: row zero is the bottom of the board.
var cells: Array[int] = []
var score := 0
func _init() -> void:
	cells.resize(16)
	cells.fill(0)
func spawn(rng: RandomNumberGenerator) -> bool:
	if not cells.has(0): return false
	while true:
		var i := mini(int(rng.randf()*4),3)*4+mini(int(rng.randf()*4),3)
		if cells[i]==0:
			cells[i] = 4 if rng.randf()*10<1 else 2
			return true
	return false
func move(direction: String) -> bool:
	var before := cells.duplicate()
	for lane in 4:
		var indices: Array[int] = []
		for step in 4:
			match direction:
				"left": indices.append(lane*4+step)
				"right": indices.append(lane*4+3-step)
				"up": indices.append((3-step)*4+lane)
				"down": indices.append(step*4+lane)
		var values: Array[int] = []
		for index in indices:
			if cells[index]>0: values.append(cells[index])
		var merged: Array[int] = []
		var i := 0
		while i<values.size():
			if i+1<values.size() and values[i]==values[i+1]:
				merged.append(values[i]*2)
				score += values[i]*2
				i += 2
			else:
				merged.append(values[i])
				i += 1
		for j in 4: cells[indices[j]] = merged[j] if j<merged.size() else 0
	return cells!=before
func is_game_over() -> bool:
	for row in 4:
		for col in 4:
			var i := row*4+col
			if cells[i]==0: return false
			if col<3 and cells[i]==cells[i+1]: return false
			if row<3 and cells[i]==cells[i+4]: return false
	return true
