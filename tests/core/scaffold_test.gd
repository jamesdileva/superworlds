# tests/core/scaffold_test.gd
extends GdUnitTestSuite
## Sprint 01 (M0) smoke test: proves the gdUnit4 headless runner works end-to-end.
## Pure-logic placeholder only — real system tests arrive with their milestones
## (ability scaling M2, heat decay M7, plot advance M8, save migration M10).

func test_runner_arithmetic_sanity() -> void:
	assert_int(2 + 2).is_equal(4)


func test_clampf_bounds() -> void:
	assert_float(clampf(-1.0, 0.0, 1.0)).is_equal_approx(0.0, 0.0001)
	assert_float(clampf(1.5, 0.0, 1.0)).is_equal_approx(1.0, 0.0001)
	assert_float(clampf(0.25, 0.0, 1.0)).is_equal_approx(0.25, 0.0001)


func test_array_contains() -> void:
	var values: Array[int] = [1, 2, 3]
	assert_array(values).contains([2])
	assert_int(values.size()).is_equal(3)
