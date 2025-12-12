@tool
extends Node3D

const GRASS_MATERIAL := preload("res://grass_material.tres")
const GROUND_MATERIAL := preload("res://ground.tres")
const GRASS_MESH := preload("res://grass_blade.obj")

var MAP_WIDTH : int = 256;
var TILE_SIZE : float = 5.0;
var DENSITY : float = 0.4;

var grass_multimeshes : Array[MultiMeshInstance3D] = []

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	GRASS_MATERIAL.set_shader_parameter("density", DENSITY)
	
	var grass_multimesh := create_grass_multimesh()
	
	for i in range(-MAP_WIDTH/2.0, MAP_WIDTH/2.0, TILE_SIZE):
		for j in range(-MAP_WIDTH/2.0, MAP_WIDTH/2.0, TILE_SIZE):
			var instance := MultiMeshInstance3D.new()
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			instance.material_override = GRASS_MATERIAL
			instance.position = Vector3(i, 0.0, j)
			#instance.extra_cull_margin = 1.0
			instance.multimesh = grass_multimesh
			add_child(instance)
	
func create_grass_multimesh() -> MultiMesh:
	var row_size : int = ceil(TILE_SIZE * lerpf(0.0, 10.0, DENSITY));
	var multimesh := MultiMesh.new()
	multimesh.mesh = GRASS_MESH
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.instance_count = row_size*row_size;
	
	var jitter_offset := TILE_SIZE/float(row_size) * 0.5 * 0.9;
	for i in row_size:
		for j in row_size:
			var grass_position := Vector3(i/float(row_size) - 0.5, 0, j/float(row_size) - 0.5) * TILE_SIZE
			var x_offset := randf_range(-jitter_offset, jitter_offset)
			var z_offset := randf_range(-jitter_offset, jitter_offset)
			var grass_offset := Vector3(x_offset, 0, z_offset)
			multimesh.set_instance_transform(i + j*row_size, Transform3D(Basis(), grass_position + grass_offset))
	
	return multimesh
