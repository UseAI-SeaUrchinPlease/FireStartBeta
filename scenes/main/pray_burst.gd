class_name PrayBurst
extends Control
## PRAY で SR・SSR が出たときの光（0063）。カードの真ん中に置く。
## GLOW は SSR の前ぶれ（めくる前に脈打つ光）、BURST は出た瞬間に広がる輪（SSR は回る光線も）。
## progress（0〜1）を Tween で進め、1 で消える。

enum Mode { GLOW, BURST }

const RAY_COUNT := 12
const RING_FROM := 24.0
const RING_TO := 110.0
const RAY_LENGTH := 150.0

var mode := Mode.BURST
var color := Color.WHITE
var rays := false
var progress := 0.0:
	set(value):
		progress = value
		queue_redraw()


func setup(new_mode: Mode, new_color: Color, with_rays := false) -> PrayBurst:
	mode = new_mode
	color = new_color
	rays = with_rays
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	return self


func _draw() -> void:
	if mode == Mode.GLOW:
		# 2回脈打ちながら明るくなる。外の薄い光と、白に近い芯。
		var pulse := 0.5 + 0.5 * sin(progress * TAU * 2.0 - PI / 2.0)
		var halo := color
		halo.a = 0.15 + 0.25 * pulse * progress
		draw_circle(Vector2.ZERO, 34.0 + 20.0 * pulse, halo)
		var core := color.lerp(Color.WHITE, 0.6)
		core.a = 0.5 + 0.5 * pulse * progress
		draw_circle(Vector2.ZERO, 10.0 + 8.0 * pulse * progress, core)
		return
	var fade := 1.0 - progress
	if rays:
		for i in RAY_COUNT:
			var angle := TAU * i / RAY_COUNT + progress * 0.8
			var ray := color
			ray.a = 0.55 * fade
			var direction := Vector2.from_angle(angle)
			draw_line(direction * RING_FROM, direction * (RING_FROM + RAY_LENGTH * (0.4 + 0.6 * progress)), ray, 4.0)
	var ring := color
	ring.a = fade
	draw_arc(Vector2.ZERO, lerpf(RING_FROM, RING_TO, ease(progress, 0.4)), 0.0, TAU, 48, ring, 3.0)
