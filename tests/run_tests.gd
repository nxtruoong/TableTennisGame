extends SceneTree


func _initialize() -> void:
	var suite: TestBallPhysics = TestBallPhysics.new()
	suite.run_all()
	print("Summary: %d passed, %d failed" % [suite.passed, suite.failed])
	quit(0 if suite.failed == 0 else 1)
