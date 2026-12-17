extends Node3D

# 两次绘制，网格跟随视野中心按整格平移，星空固定在远景层。
@onready var rig: Node3D = $"../CameraRig"


func _ready() -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	var lines := ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_LINES, material)
	for i in range(-110, 111):
		var color := Color("203953") if i % 5 == 0 else Color("112037")
		lines.surface_set_color(color)
		lines.surface_add_vertex(Vector3(i * 2, 0, -220))
		lines.surface_add_vertex(Vector3(i * 2, 0, 220))
		lines.surface_add_vertex(Vector3(-220, 0, i * 2))
		lines.surface_add_vertex(Vector3(220, 0, i * 2))
	lines.surface_end()
	$Grid.mesh = lines

	var rng := RandomNumberGenerator.new()
	rng.seed = 125
	var stars := ImmediateMesh.new()
	stars.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	for i in range(750):
		var p := Vector3(rng.randf_range(-105, 105), rng.randf_range(-48, 48), 0)
		var r := rng.randf_range(0.045, 0.14)
		stars.surface_set_color(Color("99ceef") if i % 9 == 0 else Color("7798be"))
		stars.surface_add_vertex(p + Vector3(-r, -r, 0))
		stars.surface_add_vertex(p + Vector3(r, -r, 0))
		stars.surface_add_vertex(p + Vector3(0, r, 0))
	stars.surface_end()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	$Stars.mesh = stars


func _process(_delta: float) -> void:
	$Grid.position = rig.position.snapped(Vector3(10, 1, 10))
	var camera: Camera3D = rig.get_node("Camera3D")
	$Stars.global_transform = camera.global_transform.translated_local(Vector3(0, 0, -400))
	$Stars.scale = Vector3.ONE * camera.size / 60.0
