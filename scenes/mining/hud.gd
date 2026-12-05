class_name Hud
extends Control
## 左上に 温度 / 目標温度、右上に 残り秒数・フェーズ・スクロール倍率。フェーズクリアで「PHASE n」を出す。

@onready var _heat_label: Label = %HeatLabel
@onready var _time_label: Label = %TimeLabel
@onready var _phase_label: Label = %PhaseLabel
@onready var _scroll_label: Label = %ScrollLabel
@onready var _banner: Label = %Banner


func show_state(heat: float, target: float, time_left: float, phase: int, scroll_rate: float) -> void:
	_heat_label.text = "%d / %d℃" % [floori(heat), floori(target)]
	_time_label.text = "残り %d秒" % ceili(maxf(time_left, 0.0))
	_phase_label.text = "PHASE %d" % phase
	_scroll_label.text = "×%.2f" % scroll_rate


func show_phase(phase: int) -> void:
	_banner.text = "PHASE %d" % phase
	_banner.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_interval(0.8)
	tween.tween_property(_banner, "modulate:a", 0.0, 0.4)
