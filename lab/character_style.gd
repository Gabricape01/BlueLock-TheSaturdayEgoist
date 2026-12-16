extends Node
## Attach to a wrapper containing an instantiated GLB, or call apply_style(model).
const TOON = preload("anime_toon.gdshader")
const INK = preload("anime_outline.gdshader")
@export var outlines := true
@export_range(0.0, 0.008, 0.0001) var outline_width := 0.0015
var _cache: Dictionary = {}

func _ready() -> void:
	apply_style(self)

func apply_style(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for i in range(mi.mesh.get_surface_count()):
				var src := mi.get_active_material(i) as StandardMaterial3D
				if src == null:
					continue
				# Do not outline thin face patches or decals: inverted hull causes halos.
				var label := src.resource_name.to_lower()
				var ink_on := outlines and mi.get_blend_shape_count() == 0 and not ("white" in label or "accent" in label or "lash" in label)
				var key := str(src.get_instance_id()) + str(ink_on) + str(outline_width)
				if not _cache.has(key):
					var m := ShaderMaterial.new()
					m.shader = TOON
					m.set_shader_parameter("base_color", src.albedo_color)
					if ink_on:
						var outline := ShaderMaterial.new()
						outline.shader = INK
						outline.set_shader_parameter("thickness", outline_width)
						m.next_pass = outline
					_cache[key] = m
				mi.set_surface_override_material(i, _cache[key] as Material)
