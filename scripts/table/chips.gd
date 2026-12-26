class_name Chips
extends Node3D
## A pile of chips worth a given amount.

const VALUES := [5000, 1000, 500, 100, 50, 10, 5, 1]
const R := 0.2
const H := 0.052
const PER_COLUMN := 10
static var _mesh: CylinderMesh
static var _mats := {}

var amount := -1:
	set(v):
		if v != amount:
			amount = v
			_build()
var _kinds := {}

static func shape(radius := R, height := H) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = 28
	m.rings = 1
	return m

static func paint(n: String) -> StandardMaterial3D:
	if not _mats.has(n):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://assets/chips/%s.png" % n)
		m.roughness = 0.42
		m.metallic_specular = 0.35
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_mats[n] = m
	return _mats[n]

## Chips making up an amount, split a little so a pile looks like a pile.
static func split(value: int) -> Dictionary:
	var out := {}
	for i in VALUES.size():
		var v: int = VALUES[i]
		var k := value / v
		if k > 0 and i + 1 < VALUES.size() and value % v == 0 and v in [100, 500, 1000] and k <= 5:
			k -= 1                              # change for the last big chip
		if k > 0:
			out[v] = mini(k, 40)
			value -= k * v
	return out

func _build() -> void:
	if _mesh == null:
		_mesh = shape()
	var parts := split(maxi(amount, 0))
	var columns := []
	for v in parts:
		var left: int = parts[v]
		while left > 0:
			columns.append([v, mini(left, PER_COLUMN)])
			left -= PER_COLUMN
	var per := {}
	for i in columns.size():
		# columns stand in two staggered rows, centred on the node
		var row := i % 2
		var wide := ceili(columns.size() / 2.0) - 1
		var base := Vector3((i / 2 - wide / 2.0) * 0.43 + row * 0.215, 0, (row - 0.5) * 0.37 if columns.size() > 1 else 0.0)
		for k in columns[i][1]:
			var wob := Vector3(sin(k * 5.3 + i), 0, cos(k * 7.1 + i)) * 0.008
			var t := Transform3D(Basis(Vector3.UP, k * 1.7 + i), base + wob + Vector3(0, H * (k + 0.5), 0))
			per.get_or_add(columns[i][0], []).append(t)
	for v in _kinds:
		_kinds[v].visible = per.has(v)
	for v in per:
		if not _kinds.has(v):
			var n := MultiMeshInstance3D.new()
			n.multimesh = MultiMesh.new()
			n.multimesh.transform_format = MultiMesh.TRANSFORM_3D
			n.multimesh.mesh = _mesh
			n.material_override = paint("chip_%d" % v)
			add_child(n)
			_kinds[v] = n
		var mm: MultiMesh = _kinds[v].multimesh
		mm.instance_count = per[v].size()
		for i in per[v].size():
			mm.set_instance_transform(i, per[v][i])
