extends RefCounted
## Expeditions V4 chapter-map look for the full campaign's generated rooms.
## Visual only: geometry, positions, collision and walkable areas are unchanged;
## only the materials of floors and wall blocks follow the V4 chapter maps
## (scenes/chapter_maps_v2 in Expeditions V4: region_v3 floors, chapter_rock walls,
## lake_depth water).

const REGION := preload("res://art/chapter_maps_v2/region_v3.gdshader")
const ROCK := preload("res://art/chapter_maps_v2/chapter_rock_tinted.gdshader")
const WATER := preload("res://art/chapter_maps_v2/lake_depth.gdshader")
const STYLES := ["cave", "mine", "lake", "shadow", "prison", "surface"]
## Exact parameters of the V4 chapter map scenes (Region / Rock sub-resources).
const V4 := {
	"cave": {"ground": Color(0.3647, 0.3020, 0.2510), "detail": Color(0.6667, 0.5569, 0.4431), "trace": Color(0.4471, 0.8235, 0.7608), "strata": .3, "glimmer": .027, "wall": Color("#4b4038")},
	"mine": {"ground": Color(0.4000, 0.3137, 0.2588), "detail": Color(0.7882, 0.5529, 0.3765), "trace": Color(0.9569, 0.6392, 0.4235), "strata": .55, "glimmer": .027, "wall": Color("#4d3a2e")},
	"lake": {"ground": Color(0.4745, 0.5412, 0.5020), "detail": Color(0.6157, 0.8667, 0.8510), "trace": Color(0.5098, 0.8980, 0.9176), "strata": .3, "glimmer": .085, "wall": Color("#2f4f5c")},
	"shadow": {"ground": Color(0.2314, 0.2510, 0.3451), "detail": Color(0.4902, 0.4471, 0.7137), "trace": Color(0.7686, 0.6549, 0.9882), "strata": .55, "glimmer": .085, "wall": Color("#2c2c45")},
	"prison": {"ground": Color(0.3333, 0.3490, 0.3843), "detail": Color(0.6549, 0.6039, 0.5176), "trace": Color(0.8980, 0.5686, 0.4431), "strata": .3, "glimmer": .027, "wall": Color("#3b3d4a")},
	"surface": {"ground": Color(0.3765, 0.4000, 0.4863), "detail": Color(0.8510, 0.6980, 0.4392), "trace": Color(1.0000, 0.8157, 0.5412), "strata": .3, "glimmer": .027, "wall": Color("#454a5e")},
}

static var _cache := {}

## Floor material: the V4 region pattern (rock ridges, mine planks, lake salt lines,
## shadow facets, prison blocks, surface slabs). The low "natural" ground under the
## routes becomes deep V4 lake water in the lake chapter and dark bedrock elsewhere.
static func floor_material(style: String, natural := false) -> Material:
	var key := "floor:%s:%s" % [style, natural]
	if _cache.has(key):
		return _cache[key]
	var look: Dictionary = V4.get(style, V4.cave)
	var material := ShaderMaterial.new()
	if natural and style == "lake":
		material.shader = WATER
	elif natural:
		material.shader = ROCK
		material.set_shader_parameter("base_color", (look.wall as Color).darkened(.45))
		material.set_shader_parameter("trace_tint", look.trace)
		material.set_shader_parameter("strata_strength", look.strata)
		material.set_shader_parameter("glimmer", look.glimmer)
	else:
		material.shader = REGION
		material.set_shader_parameter("region", maxi(STYLES.find(style), 0))
		material.set_shader_parameter("ground_color", look.ground)
		material.set_shader_parameter("detail_color", look.detail)
	_cache[key] = material
	return material

## Wall material: V4 chapter rock with its coloured strata veins.
static func wall_material(style: String, lighter := false) -> Material:
	var key := "wall:%s:%s" % [style, lighter]
	if _cache.has(key):
		return _cache[key]
	var look: Dictionary = V4.get(style, V4.cave)
	var material := ShaderMaterial.new()
	material.shader = ROCK
	var wall: Color = look.wall
	material.set_shader_parameter("base_color", wall.lightened(.22) if lighter else wall)
	material.set_shader_parameter("trace_tint", look.trace)
	material.set_shader_parameter("strata_strength", look.strata)
	material.set_shader_parameter("glimmer", look.glimmer)
	_cache[key] = material
	return material
