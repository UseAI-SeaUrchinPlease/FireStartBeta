extends SceneTree

var _failures := 0


func _init() -> void:
	_check(Rules.target_heat(1) == 100.0, "phase 1 needs 100")
	_check(Rules.target_heat(2) == 125.0, "phase 2 needs 125")
	_check(Rules.target_heat(3) == 152.0, "phase 3 adds the (n-1)(n-2) term")

	Rules.base_scroll_speed = 10.0
	_check(is_equal_approx(Rules.scroll_speed(1), 10.0), "phase 1 scrolls at the base speed")
	_check(is_equal_approx(Rules.scroll_speed(3), 12.4), "each phase adds 0.12 of the base")

	_check(Rules.ash_for(1, 0.0) == 2, "a run that dies at once still gives 2 ash")
	_check(Rules.ash_for(3, 120.0) == 28, "ash is (n-1)*8 + heat/12 + 2")

	var a := ColumnGenerator.new(42)
	var b := ColumnGenerator.new(42)
	var same := true
	var open := true
	var valid := true
	for i in 40:
		var column_a := a.column(i)
		same = same and column_a == b.column(i)
		valid = valid and column_a.size() == ColumnGenerator.ROWS
		if i < ColumnGenerator.OPEN_COLUMNS:
			open = open and column_a.all(func(block: Rules.Block) -> bool: return block == Rules.Block.EMPTY)
	_check(same, "the same seed gives the same columns")
	_check(open, "the first five columns are empty")
	_check(valid, "every column has six rows")
	var other := ColumnGenerator.new(7)
	var differs := false
	for i in 40:
		differs = differs or other.column(i) != ColumnGenerator.new(42).column(i)
	_check(differs, "another seed gives another board")

	_check(Campfire.flame_color(0.0) == Campfire.FLAME_COLORS[0], "an empty fire is red")
	_check(Campfire.flame_color(1.0) == Campfire.FLAME_COLORS[-1], "a fire at the target is white")
	_check(Campfire.flame_color(3.0) == Campfire.FLAME_COLORS[-1], "the colour stops at white past the target")
	var mid := Campfire.flame_color(0.15)
	_check(mid.g > Campfire.FLAME_COLORS[0].g and mid.g < Campfire.FLAME_COLORS[1].g, "the colour blends between stops")

	if _failures == 0:
		print("test_rules: OK")
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL: " + message)
