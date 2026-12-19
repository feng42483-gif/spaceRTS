class_name CombatTarget
extends Node3D

const Grid = preload("res://game/movement/spatial_grid.gd")
enum Team { PLAYER, ENEMY, NEUTRAL }

@export var team := Team.PLAYER
@export var stats: ShipStats
@export var attackable := true

var hp: int
var _grid: Grid


func _ready() -> void:
	if not stats:
		stats = ShipStats.new()
	hp = stats.max_hp


func join_grid(grid: Grid) -> void:
	if _grid and _grid != grid:
		_grid.remove(self)
	_grid = grid
	grid.update(self)


func _exit_tree() -> void:
	if _grid:
		_grid.remove(self)
		_grid = null


func is_alive() -> bool:
	return hp > 0 and is_inside_tree() and not is_queued_for_deletion()


func can_be_attacked_by(observer: CombatTarget) -> bool:
	return attackable and is_alive() and observer.is_alive() and _grid == observer._grid \
		and team != Team.NEUTRAL and observer.team != Team.NEUTRAL and team != observer.team


func take_damage(amount: int) -> void:
	if not is_alive() or not attackable or amount <= 0:
		return
	hp = maxi(0, hp - amount)
	if hp == 0:
		_destroy()


func _destroy() -> void:
	if _grid:
		_grid.remove(self)
	set_physics_process(false)
	queue_free()
