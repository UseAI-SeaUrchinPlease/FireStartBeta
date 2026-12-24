extends Node

const RUN := preload("res://scenes/mining/Mining.tscn")
const STARTS := [1560, 2080, 2600]
const TITLES := ["破壊デッキ", "黄金デッキ", "磁石デッキ"]
const DECKS := [
	{"meteor": 5, "drill": 5, "blast": 5, "chain": 5, "range": 5},
	{"golden": 5, "goldw": 5, "alch": 5, "combo": 3, "bless": 3},
	{"magnet": 5, "rain": 5, "freeze": 5, "pierce": 5, "spark": 5},
]
const PRAY_DECK := {"mspd": 2, "chain": 1, "wood": 1, "spark": 2, "range": 1}
const EMBER := Vector2(Mining.EMBER_CELL) * Board.CELL + Vector2(16, 184)
var frame := 0
var game := SubViewport.new()
var run: Mining
var overlay := CanvasLayer.new()
var cursor := Node2D.new()
var curtain := ColorRect.new()
var caption := Label.new()
var band := ColorRect.new()
var title := Node2D.new()
var target := Vector2i(6, 2)
var highlights := {}


func _ready() -> void:
	seed(237)
	Audio.rng.seed = 237
	# 実際の入力を転送せず、ゲームにだけ台本のイベントを渡す。
	game.size = Vector2i(1920, 1080)
	game.size_2d_override = Vector2i(640, 360)
	game.size_2d_override_stretch = true
	game.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(game)
	var screen := TextureRect.new()
	screen.texture = game.get_texture()
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.size = Vector2(640, 360)
	add_child(screen)
	overlay.layer = 10
	add_child(overlay)
	band.position.y = 320
	band.size = Vector2(640, 40)
	band.color = Color(0, 0, 0, 0.8)
	overlay.add_child(band)
	_label(band, caption, "", 0, 23)
	overlay.add_child(title)
	overlay.add_child(cursor)
	cursor.draw.connect(_arrow)
	curtain.size = Vector2(640, 360)
	curtain.color = Color.BLACK
	overlay.add_child(curtain)
	_start({}, 1, 237)


func _label(parent: Node, label: Label, words: String, y: int, pixels: int) -> void:
	label.text = words
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.position.y = y
	label.size = Vector2(640, 40)
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", Color.WHITE)
	parent.add_child(label)


func _arrow() -> void:
	for points in [[0,0, 0,16, 4,12, 7,18, 11,16, 8,10, 14,10],
			[1,2, 1,13, 4,10, 8,16, 9,15, 6,9, 11,9]]:
		var shape := PackedVector2Array()
		for i in range(0, points.size(), 2):
			shape.append(Vector2(points[i], points[i+1]))
		cursor.draw_colored_polygon(shape, Color.BLACK if points[0] == 0 else Color.WHITE)


func _start(cards: Dictionary, phase: int, value: int) -> void:
	get_tree().paused = false
	if run:
		run.free()
	seed(value)
	run = RUN.instantiate()
	run.set_meta(&"pv", value)
	run.cards = cards.duplicate()
	run.phase = phase
	game.add_child(run)
	run.set_process(false)
	target = Vector2i(5, 2)


func _process(_delta: float) -> void:
	var fade := clampf(minf(frame / 30.0, (3599 - frame) / 59.0), 0, 1)
	curtain.color.a = 1.0 - fade
	if frame >= 3540:
		AudioServer.set_bus_volume_db(0, linear_to_db(maxf(fade, 0.00001)))
	if frame < 840:
		_opening()
	elif frame < 1560:
		_pray()
	elif frame < 3120:
		_showcase((frame - 1560) / 520)
	elif frame == 3120:
		_end_card()
	frame += 1
	if frame == 3600:
		print("PV ", highlights)
		var ok := highlights.has_all(["clear", "swap", "perfect", "gold", "rainbow", "freeze"]) \
				and not highlights.keys().any(func(key: String) -> bool: return key.begins_with("over"))
		get_tree().quit(0 if ok else 1)


func _opening() -> void:
	if frame < 240:
		caption.text = "火をおこせ。"
		cursor.position = Vector2(360, 296).lerp(EMBER, smoothstep(15, 65, frame))
		run.step(1.0 / 60, Vector2.RIGHT, run._board.cell_of(run._board.to_local(cursor.position)))
		return
	if frame == 240:
		run.time_left = 12
		run.heat = 70
	caption.text = "掘ったブロックが、焚き火の温度になる" if frame < 570 else "画面は止まらない"
	_dig()
	if run.phase > 1:
		_mark("clear")


func _dig() -> void:
	while not run._board.is_solid(target) and target.x < int(run.scroll_x / Board.CELL) + 19:
		target.x += 1
	var center := run._board.to_global(Vector2(target) * Board.CELL + Vector2(16, 16))
	cursor.position = cursor.position.move_toward(center, 7)
	var cell := run._board.cell_of(run._board.to_local(cursor.position))
	run.step(1.0 / 60, Vector2.RIGHT, cell)


func _pray() -> void:
	if frame == 840:
		_start(PRAY_DECK, 2, 238)
		run.ash = Gacha.cost(1)
		run._show_ash()
		var probe := RandomNumberGenerator.new()
		for value in 2000:
			probe.seed = value
			if Gacha.pull(run.cards, 1, probe).draws[0].id == "meteor":
				run.rng.seed = value
				break
		var space := InputEventKey.new()
		space.physical_keycode = KEY_SPACE
		space.pressed = true
		run._unhandled_input(space)
		run.pray_window.scale = Vector2.ONE * 0.88
		run.pray_window.position = Vector2(38, 0)
		# 窓を縮めると暗い幕も縮んで端が明るく残るので、幕だけ画面いっぱいに戻す。
		var dim: ColorRect = run.pray_window.get_node("ResultLayer/Dim")
		dim.set_anchors_preset(Control.PRESET_TOP_LEFT)
		dim.position = -run.pray_window.position / 0.88
		dim.size = Vector2(640, 360) / 0.88
	caption.text = "灰で、カードを引く" if frame < 1200 else "デッキを組む"
	var window := run.pray_window
	if frame in [1130, 1170] and window.closeup:
		window.closeup.press()
	cursor.visible = frame >= 1200
	if not cursor.visible:
		return
	var source := window.slot_center(run.deck.size() + 1)
	var dest := window.slot_center(2)
	var pos := Vector2(320, 140).lerp(source, smoothstep(1200, 1275, frame))
	pos = pos.lerp(dest, smoothstep(1300, 1420, frame))
	pos.y -= 36 * sin(PI * smoothstep(1300, 1420, frame))
	pos = pos.lerp(Vector2(510, 125), smoothstep(1450, 1510, frame))
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	motion.relative = pos - cursor.position
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT if frame > 1290 and frame <= 1430 else 0
	cursor.position = pos
	game.push_input(motion, true)
	if frame in [1290, 1430]:
		var click := InputEventMouseButton.new()
		click.position = pos
		click.global_position = pos
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = frame == 1290
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if click.pressed else 0
		game.push_input(click, true)
	if run.deck[2] == "meteor" and run.held.is_empty():
		_mark("swap")


func _showcase(index: int) -> void:
	var t: int = frame - STARTS[index]
	if t == 0:
		_start(DECKS[index], 7 if index == 1 else 5, 240 + index)
		band.hide()
		cursor.hide()
		var dim := ColorRect.new()
		dim.size = Vector2(640, 360)
		dim.color = Color(0, 0, 0, 0.82)
		title.add_child(dim)
		_label(title, Label.new(), TITLES[index], 62, 32)
		for i in 5:
			var id := run.deck[i]
			var card := CardView.new().setup(Cards.find(id), run.cards[id])
			card.position = Vector2(88 + i * 96, 126)
			card.mouse_filter = Control.MOUSE_FILTER_IGNORE
			title.add_child(card)
		get_tree().paused = true
	if t < 90:
		return
	if t == 90:
		get_tree().paused = false
		for child in title.get_children():
			child.free()
		cursor.show()
		cursor.position = Vector2(176, 248)
	if index == 0:
		var u := (t - 90) / 60.0
		cursor.position = Vector2(104 + 500 * pingpong(u * 0.7, 1), 264 + 69 * sin(u * 14))
		run.step(1.0 / 60, Vector2.RIGHT, run._board.cell_of(run._board.to_local(cursor.position)))
		if run._perfect_done:
			_mark("perfect")
	else:
		_dig()
		if index == 1:
			if run._campfire.gold > 0.5:
				_mark("gold")
			if run._campfire.rainbow > 0.5:
				_mark("rainbow")
		elif run._freeze_left > 0:
			_mark("freeze")
	if run._over:
		_mark("over%d" % index)


func _mark(key: String) -> void:
	if not highlights.has(key):
		highlights[key] = frame


func _end_card() -> void:
	run.free()
	Audio.play_title_music()
	cursor.hide()
	var bg := ColorRect.new()
	bg.size = Vector2(640, 360)
	bg.color = Color("110d19")
	title.add_child(bg)
	var logo := Sprite2D.new()
	logo.texture = preload("res://images/logo.png")
	logo.scale = Vector2(2, 2)
	logo.position = Vector2(320, 88)
	title.add_child(logo)
	var fire := Campfire.new()
	fire.position = Vector2(320, 246)
	fire.ratio = 0.8
	fire.settle()
	title.add_child(fire)
	_label(title, Label.new(), "試遊できます", 280, 30)
