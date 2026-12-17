class_name ShipStats
extends Resource

# 舰种配置由同型舰共享。运行时数值保存在 CombatShip 上。
@export_range(1, 10000, 1, "or_greater") var max_hp := 120
@export_range(0.1, 80.0) var speed := 8.0
@export_range(1.0, 720.0) var turn_degrees := 220.0
@export_range(0.0, 200.0) var sensor_range := 30.0
@export_range(0.0, 200.0) var weapon_range := 10.0
@export_range(1, 10000) var damage := 12
@export_range(0.05, 30.0, 0.05, "suffix:s") var cooldown := 0.8
@export_range(0.0, 200.0) var chase_limit := 24.0
@export_range(0.5, 30.0, 0.5, "suffix:Hz") var decision_hz := 5.0
