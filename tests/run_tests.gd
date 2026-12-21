extends SceneTree


func _initialize() -> void:
	var physics_suite: TestBallPhysics = TestBallPhysics.new()
	physics_suite.run_all()
	var rig_suite: TestPlayerRig = TestPlayerRig.new()
	rig_suite.run_all()
	var footwork_suite: TestFootwork = TestFootwork.new()
	footwork_suite.run_all()

	var total_passed: int = physics_suite.passed + rig_suite.passed + footwork_suite.passed
	var total_failed: int = physics_suite.failed + rig_suite.failed + footwork_suite.failed
	print("Summary: %d passed, %d failed" % [total_passed, total_failed])
	quit(0 if total_failed == 0 else 1)
