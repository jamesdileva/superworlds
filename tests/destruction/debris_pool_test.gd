# tests/destruction/debris_pool_test.gd
extends GdUnitTestSuite
## Sprint 05 (M4, Specs §5.2): the hard debris cap — overflow converts the OLDEST active
## bodies to frozen ghost rubble instead of letting the count grow.

func _make_pool(cap: int) -> DebrisPool:
	var pool := DebrisPool.new()
	var tuning := DestructionTuning.new()
	tuning.debris_cap = cap
	pool.tuning = tuning
	add_child(auto_free(pool))
	return pool


func _make_body() -> RigidBody3D:
	var body := RigidBody3D.new()
	var shape_node := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.2
	shape_node.shape = sphere
	body.add_child(shape_node)
	add_child(auto_free(body))
	return body


func test_cap_converts_oldest_bodies() -> void:
	var pool := _make_pool(3)
	var bodies: Array[RigidBody3D] = []
	for _i in 5:
		var body := _make_body()
		bodies.append(body)
		pool.register(body)
	assert_int(pool.active_count()).is_equal(3)
	assert_bool(bodies[0].freeze).is_true() # oldest two converted to ghost rubble
	assert_bool(bodies[1].freeze).is_true()
	assert_bool(bodies[4].freeze).is_false() # newest still live debris
	assert_int(bodies[0].collision_layer).is_equal(0)


func test_under_cap_stays_live() -> void:
	var pool := _make_pool(200)
	for _i in 4:
		pool.register(_make_body())
	assert_int(pool.active_count()).is_equal(4)
