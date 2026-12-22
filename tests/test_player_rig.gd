class_name TestPlayerRig
extends RefCounted

const _RIG_SCENE_PATH: String = "res://assets/characters/player_rigged.glb"

var passed: int = 0
var failed: int = 0
var failures: Array[String] = []
var _case_assertions: int = 0


func run_all() -> void:
	_run_case("racket_tilt_solver_spin_signs", _test_racket_tilt_solver_spin_signs)
	_run_case("racket_tilt_solver_action_mapping", _test_racket_tilt_solver_action_mapping)
	_run_case("racket_tilt_solver_additive_delta", _test_racket_tilt_solver_additive_delta)
	_run_case("rigged_glb_skeleton_racket_and_25_actions", _test_rigged_glb_skeleton_racket_and_25_actions)
	_run_case("player_rig_controller_applies_spin_tilt", _test_player_rig_controller_applies_spin_tilt)
	_run_case("player_rig_controller_reaches_contact_height_and_aligns_face_normal", _test_player_rig_controller_reaches_contact_height_and_aligns_face_normal)
	_run_case("forehand_load_and_follow_through", _test_forehand_motion)
	_run_case("racket_tilt_modifier_additive_preserves_base_pose", _test_racket_tilt_modifier_additive_preserves_base_pose)
	_run_case("player_rig_controller_syncs_footwork_and_urgent_actions", _test_player_rig_controller_syncs_footwork)
	_run_case("strike_zone_visual_syncs_rings_and_balance_bar", _test_strike_zone_visual_syncs)
	_run_case("game_config_speed_levels_1_to_10_scale_monotonically", _test_game_config_speed_levels)
	_run_case("table_tennis_sfx_synthesizes_valid_pcm_streams", _test_table_tennis_sfx_streams)
	_run_case("court_effects_ball_shadow_bounce_ripple_and_net_vibe", _test_court_effects)
	_run_case("court_effects_contact_flash_spawns_and_fades", _test_court_effects_contact_flash)
	_run_case("court_scoreboard_syncs_score_server_and_deuce", _test_court_scoreboard)
	_run_case("court_callouts_spawns_rises_fades_and_respects_hardcore", _test_court_callouts)
	_run_case("spin_aura_describes_shot_and_spin_for_all_shot_types", _test_spin_aura_describe_shot_and_spin)
	_run_case("showcase_presets_1_to_9_solve_physical_contact", _test_showcase_presets_1_to_9)


func _run_case(case_name: String, fn: Callable) -> void:
	var before_failures: int = failures.size()
	_case_assertions = 0
	var completed: Variant = fn.call()
	if completed != true:
		failures.append("Test function aborted abnormally before completion")
	elif _case_assertions == 0:
		failures.append("Test function executed zero assertions")
	if failures.size() == before_failures:
		passed += 1
		print("[PASS] %s (%d assertions)" % [case_name, _case_assertions])
	else:
		failed += 1
		print("[FAIL] %s" % case_name)
		for i: int in range(before_failures, failures.size()):
			print("       - %s" % failures[i])


func _assert_true(condition: bool, message: String) -> void:
	_case_assertions += 1
	if not condition:
		failures.append(message)


func _test_racket_tilt_solver_spin_signs() -> bool:
	var fh_top: Vector3 = RacketTiltSolver.solve_tilt_degrees(TableSpec.ShotMode.DRIVE, 1.0, 0.0, false, false)
	var fh_chop: Vector3 = RacketTiltSolver.solve_tilt_degrees(TableSpec.ShotMode.CHOP, -1.0, 0.0, false, false)
	var fh_push: Vector3 = RacketTiltSolver.solve_tilt_degrees(TableSpec.ShotMode.PUSH, -0.85, 0.0, false, false)
	var fh_flat: Vector3 = RacketTiltSolver.solve_tilt_degrees(TableSpec.ShotMode.FLAT_HIT, 0.0, 0.0, false, false)
	var fh_smash: Vector3 = RacketTiltSolver.solve_tilt_degrees(TableSpec.ShotMode.FLAT_HIT, 0.0, 0.0, false, true)

	_assert_true(fh_top.y > 40.0 and fh_top.y <= 48.0, "FH topspin should close face (+y up to 48), got %.2f" % fh_top.y)
	_assert_true(fh_chop.y < -45.0 and fh_chop.y >= -52.0, "FH backspin chop should open face (-y down to -52), got %.2f" % fh_chop.y)
	_assert_true(fh_push.y < -30.0 and fh_push.y >= -52.0, "FH push should open face (-y), got %.2f" % fh_push.y)
	_assert_true(absf(fh_flat.y) < 0.01 and absf(fh_flat.x) < 0.01 and absf(fh_flat.z) < 0.01, "Neutral flat hit should be zero tilt")
	_assert_true(fh_smash.y > 15.0 and fh_smash.y <= 48.0, "High smash should close face downward (+y), got %.2f" % fh_smash.y)

	var fh_right_side: Vector3 = RacketTiltSolver.solve_tilt_degrees(TableSpec.ShotMode.DRIVE, 0.0, 1.0, false, false)
	var fh_left_side: Vector3 = RacketTiltSolver.solve_tilt_degrees(TableSpec.ShotMode.DRIVE, 0.0, -1.0, false, false)
	_assert_true(fh_right_side.x < -25.0 and fh_right_side.x >= -32.0, "Right sidespin should yaw negative x, got %.2f" % fh_right_side.x)
	_assert_true(fh_right_side.z > 10.0 and fh_right_side.z <= 14.0, "Right sidespin should roll positive z, got %.2f" % fh_right_side.z)
	_assert_true(fh_left_side.x > 25.0 and fh_left_side.x <= 32.0, "Left sidespin should yaw positive x, got %.2f" % fh_left_side.x)
	_assert_true(fh_left_side.z < -10.0 and fh_left_side.z >= -14.0, "Left sidespin should roll negative z, got %.2f" % fh_left_side.z)

	var fh_compound: Vector3 = RacketTiltSolver.solve_tilt_degrees(TableSpec.ShotMode.DRIVE, 0.85, 0.90, false, false)
	var bh_compound: Vector3 = RacketTiltSolver.solve_tilt_degrees(TableSpec.ShotMode.DRIVE, 0.85, 0.90, true, false)
	_assert_true(is_equal_approx(bh_compound.y, -fh_compound.y), "Backhand should invert y tilt")
	_assert_true(is_equal_approx(bh_compound.x, -fh_compound.x), "Backhand should invert x yaw")
	_assert_true(is_equal_approx(bh_compound.z, fh_compound.z), "Backhand should preserve z tip roll sign")

	var clamped: Vector3 = RacketTiltSolver.solve_tilt_degrees(TableSpec.ShotMode.DRIVE, 5.0, -5.0, false, false)
	_assert_true(clamped.y <= 48.0 and clamped.x <= 32.0 and clamped.z >= -14.0, "Extreme inputs must stay clamped to physical bounds")

	var q: Quaternion = RacketTiltSolver.solve_tilt_quaternion(TableSpec.ShotMode.DRIVE, 0.85, 0.90, false, false)
	var expected_q: Quaternion = Basis.from_euler(
		Vector3(deg_to_rad(fh_compound.x), deg_to_rad(fh_compound.y), deg_to_rad(fh_compound.z)),
		EULER_ORDER_XYZ
	).get_rotation_quaternion()
	_assert_true(absf(q.length() - 1.0) < 1e-4, "Solved quaternion must be unit length")
	_assert_true(absf(q.dot(expected_q)) > 0.9999, "Solved quaternion must match XYZ Euler composition")
	return true


func _test_racket_tilt_solver_action_mapping() -> bool:
	_assert_true(RacketTiltSolver.EXPECTED_ACTIONS.size() == 25, "Expected 25 actions, got %d" % RacketTiltSolver.EXPECTED_ACTIONS.size())
	_assert_true(RacketTiltSolver.LOOPING_ACTIONS.size() == 7, "Expected 7 looping actions, got %d" % RacketTiltSolver.LOOPING_ACTIONS.size())

	for loop_act: StringName in RacketTiltSolver.LOOPING_ACTIONS:
		_assert_true(RacketTiltSolver.is_looping_action(loop_act), "Expected %s to be looping" % String(loop_act))
	_assert_true(not RacketTiltSolver.is_looping_action(&"fh_drive_topspin"), "fh_drive_topspin must be one-shot")
	_assert_true(not RacketTiltSolver.is_looping_action(&"fh_smash"), "fh_smash must be one-shot")
	_assert_true(not RacketTiltSolver.is_looping_action(&"fh_push"), "fh_push must be one-shot")
	_assert_true(not RacketTiltSolver.is_looping_action(&"bh_push"), "bh_push must be one-shot")

	_assert_true(RacketTiltSolver.action_for_shot(TableSpec.ShotMode.DRIVE, 0.95, 0.0, 0.75, false, false) == &"fh_drive_topspin", "FH drive maps to fh_drive_topspin")
	_assert_true(RacketTiltSolver.action_for_shot(TableSpec.ShotMode.DRIVE, 0.95, 0.0, 0.75, true, false) == &"bh_drive_topspin", "BH drive maps to bh_drive_topspin")
	_assert_true(RacketTiltSolver.action_for_shot(TableSpec.ShotMode.DRIVE, 0.10, 1.0, 0.60, false, false) == &"fh_sidespin_right", "FH right sidespin maps to fh_sidespin_right")
	_assert_true(RacketTiltSolver.action_for_shot(TableSpec.ShotMode.DRIVE, 0.10, -1.0, 0.60, false, false) == &"fh_sidespin_left", "FH left sidespin maps to fh_sidespin_left")
	_assert_true(RacketTiltSolver.action_for_shot(TableSpec.ShotMode.CHOP, -1.0, 0.0, 0.80, false, false) == &"fh_chop_backspin", "FH chop maps to fh_chop_backspin")
	_assert_true(RacketTiltSolver.action_for_shot(TableSpec.ShotMode.CHOP, -1.0, 0.0, 0.80, true, false) == &"bh_chop_backspin", "BH chop maps to bh_chop_backspin")
	_assert_true(RacketTiltSolver.action_for_shot(TableSpec.ShotMode.PUSH, -0.85, 0.0, 0.15, false, false) == &"fh_push", "Forehand push maps to fh_push")
	_assert_true(RacketTiltSolver.action_for_shot(TableSpec.ShotMode.PUSH, -0.85, 0.0, 0.90, true, false) == &"bh_push", "Backhand push maps to bh_push")
	_assert_true(RacketTiltSolver.action_for_shot(TableSpec.ShotMode.FLAT_HIT, 0.0, 0.0, 0.60, false, false) == &"fh_flat_hit", "Flat hit maps to fh_flat_hit")
	_assert_true(RacketTiltSolver.action_for_shot(TableSpec.ShotMode.FLAT_HIT, 0.0, 0.0, 0.60, false, true) == &"fh_smash", "High smash maps to fh_smash")
	_assert_true(is_equal_approx(RacketTiltSolver.contact_time_for_action(&"fh_drive_topspin"), 18.0 / 30.0), "Forehand contact should match the rising sweep at frame 18")
	_assert_true(is_equal_approx(RacketTiltSolver.contact_time_for_action(&"bh_drive_topspin"), 12.0 / 30.0), "bh_drive_topspin contact time must be 12/30")
	_assert_true(is_equal_approx(RacketTiltSolver.contact_time_for_action(&"fh_chop_backspin"), 16.0 / 30.0), "fh_chop_backspin contact time must be 16/30")
	_assert_true(is_equal_approx(RacketTiltSolver.contact_time_for_action(&"serve_toss_stroke"), 20.0 / 30.0), "serve_toss_stroke contact time must be 20/30")
	_assert_true(is_equal_approx(RacketTiltSolver.contact_time_for_action(&"idle_ready"), 0.0), "idle_ready contact time must be 0.0")
	return true


func _test_racket_tilt_solver_additive_delta() -> bool:
	var fh_delta: Vector3 = RacketTiltSolver.solve_additive_delta_degrees(&"fh_drive_topspin", TableSpec.ShotMode.DRIVE, 0.95, 0.0, false, false)
	_assert_true(fh_delta.y > 5.0 and fh_delta.y < 12.0, "FH drive topspin delta should refine nominal 38 deg without double-tilting, got %.2f" % fh_delta.y)
	_assert_true(absf(fh_delta.x) < 0.01 and absf(fh_delta.z) < 0.01, "Pure topspin drive delta should keep x/z near zero")

	var chop_delta: Vector3 = RacketTiltSolver.solve_additive_delta_degrees(&"fh_chop_backspin", TableSpec.ShotMode.CHOP, -1.0, 0.0, false, false)
	_assert_true(chop_delta.y < -2.0 and chop_delta.y > -8.0, "Heavy FH chop delta should open slightly past nominal -48 deg, got %.2f" % chop_delta.y)

	var fh_push_delta: Vector3 = RacketTiltSolver.solve_additive_delta_degrees(&"fh_push", TableSpec.ShotMode.PUSH, -0.90, 0.0, false, false)
	var bh_push_delta: Vector3 = RacketTiltSolver.solve_additive_delta_degrees(&"bh_push", TableSpec.ShotMode.PUSH, -0.90, 0.0, true, false)
	_assert_true(absf(fh_push_delta.y) < 10.0 and absf(bh_push_delta.y) < 10.0,
		"fh_push and bh_push nominal tilts must closely match PUSH solver without double-tilting (fh=%.2f, bh=%.2f)" % [fh_push_delta.y, bh_push_delta.y])

	var idle_delta: Vector3 = RacketTiltSolver.solve_additive_delta_degrees(&"idle_ready", TableSpec.ShotMode.DRIVE, 1.0, 0.5, false, false)
	var full_drive: Vector3 = RacketTiltSolver.solve_tilt_degrees(TableSpec.ShotMode.DRIVE, 1.0, 0.5, false, false)
	_assert_true(idle_delta.is_equal_approx(full_drive), "Zero-nominal action delta must equal full solved tilt")
	return true


func _test_rigged_glb_skeleton_racket_and_25_actions() -> bool:
	var packed: PackedScene = load(_RIG_SCENE_PATH) as PackedScene
	_assert_true(packed != null, "Failed to load %s" % _RIG_SCENE_PATH)
	if packed == null:
		return true

	var rig_root: Node3D = packed.instantiate() as Node3D
	_assert_true(rig_root != null, "Instantiated GLB root must be Node3D")

	var skeleton: Skeleton3D = rig_root.find_child("Skeleton3D", true, false) as Skeleton3D
	var anim_player: AnimationPlayer = rig_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var racket_attach: BoneAttachment3D = rig_root.find_child("RacketTilt", true, false) as BoneAttachment3D
	var racket_mesh: MeshInstance3D = rig_root.find_child("JoolaRacket", true, false) as MeshInstance3D
	var body_mesh: MeshInstance3D = rig_root.find_child("PlayerBody", true, false) as MeshInstance3D

	_assert_true(skeleton != null and skeleton.get_bone_count() == 44, "Skeleton3D must exist with 44 bones, got %d" % (skeleton.get_bone_count() if skeleton != null else -1))
	var required_bones: PackedStringArray = [
		"UpperArmTwist.R", "UpperArmTwist.L", "ForearmTwist.R", "ForearmTwist.L",
		"Thumb1.R", "Thumb2.R",
		"Index1.R", "Index2.R", "Index3.R",
		"Middle1.R", "Middle2.R", "Middle3.R",
		"Ring1.R", "Ring2.R", "Ring3.R",
		"Pinky1.R", "Pinky2.R", "Pinky3.R",
		"RacketGrip", "RacketTilt",
	]
	for bone_name: String in required_bones:
		_assert_true(skeleton != null and skeleton.find_bone(bone_name) >= 0, "Skeleton3D missing required bone: %s" % bone_name)
	_assert_true(racket_attach != null and racket_attach.bone_name == "RacketTilt",
		"RacketTilt BoneAttachment3D must bind to bone RacketTilt")
	_assert_true(racket_mesh != null and racket_mesh.get_parent() == racket_attach,
		"JoolaRacket MeshInstance3D must be attached under RacketTilt")
	_assert_true(body_mesh != null and body_mesh.get_parent() == skeleton,
		"PlayerBody MeshInstance3D must be child of Skeleton3D")
	_assert_true(anim_player != null, "AnimationPlayer must exist in rigged GLB")

	if anim_player != null:
		var anim_list: PackedStringArray = anim_player.get_animation_list()
		_assert_true(anim_list.size() == 25, "GLB AnimationPlayer must contain 25 animations, got %d" % anim_list.size())
		for expected: StringName in RacketTiltSolver.EXPECTED_ACTIONS:
			_assert_true(anim_player.has_animation(expected), "Missing expected animation: %s" % String(expected))
			var anim: Animation = anim_player.get_animation(expected)
			if anim != null:
				_assert_true(anim.length > 0.1 and anim.get_track_count() >= 40,
					"Animation %s must have length > 0.1 and >= 40 tracks (got len=%.2f, tracks=%d)" % [String(expected), anim.length, anim.get_track_count()])
		var fh_anim: Animation = anim_player.get_animation(&"fh_drive_topspin")
		_assert_true(fh_anim != null and fh_anim.length >= 1.0,
			"Mocap fh_drive_topspin must span a full >= 1.0 s cycle, got %.2f" % (fh_anim.length if fh_anim != null else -1.0))
		if fh_anim != null:
			var max_keys: int = 0
			for ti: int in range(fh_anim.get_track_count()):
				max_keys = maxi(max_keys, fh_anim.track_get_key_count(ti))
			_assert_true(max_keys >= 30, "Mocap fh_drive_topspin must contain dense per-frame keys (>= 30), got %d" % max_keys)

	rig_root.free()
	return true


func _test_forehand_motion() -> bool:
	var rig := PlayerRigController.new()
	var player := rig.get_animation_player()
	var skeleton := rig.get_skeleton()
	var hips := skeleton.find_bone("Hips")
	var wrist := skeleton.find_bone("Hand.R")
	var foot := skeleton.find_bone("Foot.R")
	var fw := PlayerFootworkState.new()
	fw.recommended_action = &"aim_lock"
	rig.sync_footwork(fw, 0.016, true)
	player.advance(0.5)
	var loaded := RacketTiltModifier.compute_bone_global_pose(skeleton, hips).origin
	var planted := RacketTiltModifier.compute_bone_global_pose(skeleton, foot).origin
	var low := RacketTiltModifier.compute_bone_global_pose(skeleton, wrist).origin
	_assert_true(low.y < loaded.y, "Loaded wrist must drop below the hip")
	rig.sync_footwork(fw, 0.016, false)
	_assert_true(rig.get_current_action() == &"aim_lock", "Cancelling topspin should restore aim")
	rig.sync_footwork(fw, 0.016, true)
	player.advance(0.5)
	var req := ShotRequest.new()
	req.topspin_input = 1.0
	rig.play_shot(req, ShotResult.new())
	for frame in range(12):
		player.advance(1.0 / 60.0)
	var finish := RacketTiltModifier.compute_bone_global_pose(skeleton, hips).origin
	_assert_true(absf(finish.x - loaded.x) > 0.12, "Forehand must transfer weight across the stance")
	_assert_true(RacketTiltModifier.compute_bone_global_pose(skeleton, wrist).origin.y > low.y + 0.60, "Forehand should finish high")
	_assert_true(RacketTiltModifier.compute_bone_global_pose(skeleton, foot).origin.distance_to(planted) < 0.015, "Right foot must stay planted")
	rig.free()
	return true


func _test_player_rig_controller_applies_spin_tilt() -> bool:
	var controller: PlayerRigController = PlayerRigController.new()
	var skeleton: Skeleton3D = controller.get_skeleton()
	var anim_player: AnimationPlayer = controller.get_animation_player()
	var modifier: RacketTiltModifier = controller.get_tilt_modifier()

	_assert_true(skeleton != null, "PlayerRigController must expose Skeleton3D")
	_assert_true(anim_player != null, "PlayerRigController must expose AnimationPlayer")
	_assert_true(modifier != null and modifier.get_parent() == skeleton, "RacketTiltModifier must be attached as child of Skeleton3D")

	_assert_true(anim_player.get_animation(&"idle_ready").loop_mode == Animation.LOOP_LINEAR, "idle_ready must loop linearly")
	_assert_true(anim_player.get_animation(&"walk_forward").loop_mode == Animation.LOOP_LINEAR, "walk_forward must loop linearly")
	_assert_true(anim_player.get_animation(&"fh_drive_topspin").loop_mode == Animation.LOOP_NONE, "fh_drive_topspin must be one-shot")
	_assert_true(anim_player.get_animation(&"fh_smash").loop_mode == Animation.LOOP_NONE, "fh_smash must be one-shot")

	var bone_idx: int = skeleton.find_bone("RacketTilt")
	var top_deg: Vector3 = controller.set_spin_tilt(TableSpec.ShotMode.DRIVE, 1.0, 0.0, false, false, true)
	var top_expected_q: Quaternion = RacketTiltSolver.solve_tilt_quaternion(TableSpec.ShotMode.DRIVE, 1.0, 0.0, false, false)
	var top_pose_q: Quaternion = skeleton.get_bone_pose_rotation(bone_idx)
	_assert_true(top_deg.y > 40.0 and controller.get_current_tilt_degrees().is_equal_approx(top_deg),
		"Immediate topspin tilt should update current tilt degrees")
	_assert_true(absf(top_pose_q.dot(top_expected_q)) > 0.999,
		"RacketTilt bone pose rotation must match topspin quaternion")

	var chop_deg: Vector3 = controller.set_spin_tilt(TableSpec.ShotMode.CHOP, -1.0, 1.0, false, false, true)
	var chop_expected_q: Quaternion = RacketTiltSolver.solve_tilt_quaternion(TableSpec.ShotMode.CHOP, -1.0, 1.0, false, false)
	var chop_pose_q: Quaternion = skeleton.get_bone_pose_rotation(bone_idx)
	_assert_true(chop_deg.y < -45.0 and chop_deg.x < -25.0, "Chop + right sidespin must open y and yaw negative x")
	_assert_true(absf(chop_pose_q.dot(chop_expected_q)) > 0.999,
		"RacketTilt bone pose rotation must match chop+sidespin quaternion")

	var bh_deg: Vector3 = controller.set_spin_tilt(TableSpec.ShotMode.DRIVE, 1.0, 0.0, true, false, true)
	var bh_expected_q: Quaternion = RacketTiltSolver.solve_tilt_quaternion(TableSpec.ShotMode.DRIVE, 1.0, 0.0, true, false)
	var bh_pose_q: Quaternion = skeleton.get_bone_pose_rotation(bone_idx)
	_assert_true(bh_deg.y < -40.0, "Backhand topspin must invert y sign")
	_assert_true(absf(bh_pose_q.dot(bh_expected_q)) > 0.999,
		"RacketTilt bone pose rotation must match backhand quaternion")

	var req: ShotRequest = ShotRequest.new()
	req.mode = TableSpec.ShotMode.FLAT_HIT
	req.contact_position = Vector3(0.0, TableSpec.TABLE_HEIGHT + 0.44, 0.95)
	req.stroke_speed = 0.95
	var res: ShotResult = ShotSolver.solve(req)
	var played: StringName = controller.play_shot(req, res, false)
	_assert_true(played == &"fh_smash" and controller.get_current_action() == &"fh_smash",
		"High flat hit play_shot must trigger fh_smash")
	_assert_true(controller.get_tilt_blend_mode() == RacketTiltModifier.BlendMode.ADDITIVE,
		"play_shot must run RacketTiltModifier in ADDITIVE blend mode")
	_assert_true(anim_player.current_animation == "fh_smash", "AnimationPlayer should play fh_smash")

	controller.set_speed_scale(0.45)
	_assert_true(is_equal_approx(anim_player.speed_scale, 0.45), "set_speed_scale must update AnimationPlayer.speed_scale")

	var body_mesh: MeshInstance3D = controller.find_child("PlayerBody", true, false) as MeshInstance3D
	var racket_mesh: MeshInstance3D = controller.find_child("JoolaRacket", true, false) as MeshInstance3D
	controller.set_body_silhouette_alpha(0.42)
	_assert_true(body_mesh.material_override is StandardMaterial3D and is_equal_approx((body_mesh.material_override as StandardMaterial3D).albedo_color.a, 0.42),
		"Body silhouette alpha 0.42 must apply translucent material to PlayerBody")
	_assert_true(racket_mesh.material_override == null, "JoolaRacket must remain opaque without silhouette override")
	controller.set_body_silhouette_alpha(1.0)
	_assert_true(body_mesh.material_override == null, "Body silhouette alpha 1.0 must restore opaque PlayerBody material")

	controller.free()
	return true


func _test_player_rig_controller_reaches_contact_height_and_aligns_face_normal() -> bool:
	var controller: PlayerRigController = PlayerRigController.new()
	controller.position = Vector3(0.18, 0.0, 1.84)
	controller.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	var skeleton: Skeleton3D = controller.get_skeleton()
	var anim_player: AnimationPlayer = controller.get_animation_player()
	var modifier: RacketTiltModifier = controller.get_tilt_modifier()

	var uat_idx: int = skeleton.find_bone("UpperArmTwist.R")
	var fat_idx: int = skeleton.find_bone("ForearmTwist.R")

	var req_low: ShotRequest = ShotRequest.new()
	req_low.striker = TableSpec.CourtSide.PLAYER
	req_low.mode = TableSpec.ShotMode.CHOP
	req_low.topspin_input = -0.90
	req_low.stroke_speed = 0.72
	req_low.contact_position = Vector3(0.34, TableSpec.TABLE_HEIGHT + 0.04, 1.32)
	req_low.incoming_velocity = Vector3(0.0, -1.2, 8.0)
	req_low.incoming_spin = TableSpec.spin_for_travel_direction(220.0, 0.0, 1.0)
	var res_low: ShotResult = ShotSolver.solve(req_low)

	anim_player.play(&"fh_chop_backspin", 0.0)
	anim_player.seek(maxf(0.0, RacketTiltSolver.contact_time_for_action(&"fh_chop_backspin") - 0.025), true)
	var uat_before: Quaternion = skeleton.get_bone_pose_rotation(uat_idx)
	var fat_before: Quaternion = skeleton.get_bone_pose_rotation(fat_idx)

	var low_act: StringName = controller.play_shot(req_low, res_low, false)
	_assert_true(low_act == &"fh_chop_backspin", "Low chop must play fh_chop_backspin")
	var expected_low_seek: float = maxf(0.0, RacketTiltSolver.contact_time_for_action(low_act) - 0.025)
	_assert_true(absf(anim_player.current_animation_position - expected_low_seek) < 0.02,
		"play_shot must seek near contact frame (got %.3f, expected %.3f)" % [anim_player.current_animation_position, expected_low_seek])
	_assert_true(absf(skeleton.get_bone_pose_rotation(uat_idx).dot(uat_before)) > 0.9999,
		"UpperArmTwist.R local twist must be preserved by contact arm reach")
	_assert_true(absf(skeleton.get_bone_pose_rotation(fat_idx).dot(fat_before)) > 0.9999,
		"ForearmTwist.R local twist must be preserved by contact arm reach")

	var low_blade: Vector3 = controller.get_racket_blade_world_position()
	var low_normal: Vector3 = controller.get_racket_face_world_normal(false)
	var low_dot: float = low_normal.dot(res_low.face_normal)
	_assert_true(low_dot > 0.90, "Forehand low chop face normal must align with ShotResult.face_normal (dot=%.3f)" % low_dot)

	var req_high: ShotRequest = ShotRequest.new()
	req_high.striker = TableSpec.CourtSide.PLAYER
	req_high.mode = TableSpec.ShotMode.FLAT_HIT
	req_high.stroke_speed = 0.95
	req_high.contact_position = Vector3(0.34, TableSpec.TABLE_HEIGHT + 0.48, 1.32)
	req_high.incoming_velocity = Vector3(0.0, 0.2, 6.0)
	var res_high: ShotResult = ShotSolver.solve(req_high)

	var high_act: StringName = controller.play_shot(req_high, res_high, false)
	_assert_true(high_act == &"fh_smash", "High flat hit must play fh_smash")
	var high_blade: Vector3 = controller.get_racket_blade_world_position()
	var high_normal: Vector3 = controller.get_racket_face_world_normal(false)
	var high_dot: float = high_normal.dot(res_high.face_normal)
	_assert_true(high_blade.y > low_blade.y + 0.15,
		"High smash blade height (%.3f) must clearly exceed low falling contact height (%.3f + 0.15)" % [high_blade.y, low_blade.y])
	_assert_true(high_dot > 0.90, "Forehand smash face normal must align with ShotResult.face_normal (dot=%.3f)" % high_dot)

	modifier._process_modification()
	var high_dot_second: float = controller.get_racket_face_world_normal(false).dot(res_high.face_normal)
	_assert_true(high_dot_second > 0.90, "Repeated _process_modification at full contact weight must stay aligned (dot=%.3f)" % high_dot_second)

	var req_bh: ShotRequest = ShotRequest.new()
	req_bh.striker = TableSpec.CourtSide.PLAYER
	req_bh.mode = TableSpec.ShotMode.DRIVE
	req_bh.topspin_input = 0.85
	req_bh.stroke_speed = 0.72
	req_bh.contact_position = Vector3(0.05, TableSpec.TABLE_HEIGHT + 0.22, 1.34)
	req_bh.incoming_velocity = Vector3(0.0, -0.3, 6.5)
	var res_bh: ShotResult = ShotSolver.solve(req_bh)

	var bh_act: StringName = controller.play_shot(req_bh, res_bh, true)
	_assert_true(bh_act == &"bh_drive_topspin", "Backhand drive must play bh_drive_topspin")
	var bh_normal: Vector3 = controller.get_racket_face_world_normal(true)
	var bh_dot: float = bh_normal.dot(res_bh.face_normal)
	_assert_true(bh_dot > 0.90, "Backhand striking face normal must align with ShotResult.face_normal (dot=%.3f)" % bh_dot)

	_assert_true(is_equal_approx(modifier.get_contact_pose_weight(), 1.0), "Contact pose weight must start at 1.0")
	modifier._process(0.04)
	_assert_true(is_equal_approx(modifier.get_contact_pose_weight(), 1.0), "Contact pose must hold at 1.0 during hold_sec")
	modifier._process(0.15)
	var mid_weight: float = modifier.get_contact_pose_weight()
	_assert_true(mid_weight > 0.05 and mid_weight < 0.95, "Contact pose must fade smoothly mid-decay, got %.3f" % mid_weight)
	modifier._process(0.25)
	_assert_true(is_equal_approx(modifier.get_contact_pose_weight(), 0.0), "Contact pose must relax to 0.0 after hold + fade")

	controller.play_shot(req_high, res_high, false)
	_assert_true(modifier.get_contact_pose_weight() > 0.99, "Second play_shot must reactivate contact pose")
	controller.play_whiff_swing(TableSpec.ShotMode.DRIVE, 0.5, 0.0, 0.5, false)
	_assert_true(is_equal_approx(modifier.get_contact_pose_weight(), 0.0), "play_whiff_swing must clear contact pose")

	controller.play_shot(req_high, res_high, false)
	controller.set_spin_tilt(TableSpec.ShotMode.DRIVE, 0.8, 0.0, false, false, false)
	_assert_true(is_equal_approx(modifier.get_contact_pose_weight(), 0.0), "set_spin_tilt must clear contact pose")

	controller.play_shot(req_high, res_high, false)
	controller.play_action(&"idle_ready", 0.0, false)
	_assert_true(is_equal_approx(modifier.get_contact_pose_weight(), 0.0), "Switching to idle_ready must clear contact pose")

	controller.free()
	return true


func _test_racket_tilt_modifier_additive_preserves_base_pose() -> bool:
	var controller: PlayerRigController = PlayerRigController.new()
	var skeleton: Skeleton3D = controller.get_skeleton()
	var modifier: RacketTiltModifier = controller.get_tilt_modifier()
	var bone_idx: int = skeleton.find_bone("RacketTilt")

	_assert_true(modifier.blend_mode == RacketTiltModifier.BlendMode.ADDITIVE, "RacketTiltModifier must default to ADDITIVE mode")

	var animated_base_q: Quaternion = RacketTiltSolver.degrees_to_quaternion(Vector3(0.0, 28.0, 0.0))
	var delta_deg: Vector3 = Vector3(-16.0, 12.0, 6.0)
	var delta_q: Quaternion = RacketTiltSolver.degrees_to_quaternion(delta_deg)
	var expected_additive_q: Quaternion = (animated_base_q * delta_q).normalized()

	skeleton.set_bone_pose_rotation(bone_idx, animated_base_q)
	modifier.apply_tilt_immediate(delta_deg, 1.0, RacketTiltModifier.BlendMode.ADDITIVE)
	var additive_pose_q: Quaternion = skeleton.get_bone_pose_rotation(bone_idx)
	_assert_true(absf(additive_pose_q.dot(expected_additive_q)) > 0.999,
		"ADDITIVE mode must compose base_quat * tilt_quat instead of overwriting animated wrist pose")
	_assert_true(absf(additive_pose_q.dot(delta_q)) < 0.99,
		"ADDITIVE result must differ from raw OVERRIDE tilt when base pose is non-identity")

	skeleton.set_bone_pose_rotation(bone_idx, animated_base_q)
	modifier.apply_tilt_immediate(delta_deg, 1.0, RacketTiltModifier.BlendMode.OVERRIDE)
	var override_pose_q: Quaternion = skeleton.get_bone_pose_rotation(bone_idx)
	_assert_true(absf(override_pose_q.dot(delta_q)) > 0.999,
		"OVERRIDE mode must set RacketTilt directly to tilt_quat")

	controller.free()
	return true


func _test_player_rig_controller_syncs_footwork() -> bool:
	var controller: PlayerRigController = PlayerRigController.new()
	var fw: PlayerFootworkState = PlayerFootworkSim.create_default(TableSpec.CourtSide.PLAYER)
	fw.position_xz = Vector2(0.45, 1.85)
	fw.tier = PlayerFootworkState.Tier.NORMAL_STEP
	fw.body_lean_deg = Vector2(10.0, 20.0)
	fw.recommended_action = &"walk_right"

	for _i: int in range(12):
		controller.sync_footwork(fw, 0.05)

	_assert_true(controller.position.distance_to(Vector3(0.45, 0.0, 1.85)) < 0.05,
		"sync_footwork must smoothly track footwork XZ position")
	_assert_true(controller.rotation.x > 0.02 and controller.rotation.z > 0.05,
		"Forward+right lean must tilt forward (+x) and into right turn (+z), got (%.3f, %.3f)" % [controller.rotation.x, controller.rotation.z])
	_assert_true(controller.get_current_action() == &"walk_right",
		"sync_footwork must transition to walk_right, got %s" % String(controller.get_current_action()))

	controller.play_action(&"serve_toss_stroke", 0.06, false, 0.44)
	fw.position_xz = Vector2(0.75, 1.92)
	fw.recommended_action = &"walk_right"
	for _i: int in range(6):
		controller.sync_footwork(fw, 0.05)
	_assert_true(controller.get_current_action() == &"serve_toss_stroke",
		"Serve toss action lock must hold serve_toss_stroke while player steps laterally")
	_assert_true(controller.position.x > 0.65,
		"Player rig position must continue tracking WASD movement during serve toss (x=%.2f)" % controller.position.x)

	var req: ShotRequest = ShotRequest.new()
	req.mode = TableSpec.ShotMode.DRIVE
	req.topspin_input = 0.95
	var res: ShotResult = ShotSolver.solve(req)
	controller.play_shot(req, res, false)
	_assert_true(controller.get_current_action() == &"fh_drive_topspin", "play_shot must lock onto fh_drive_topspin")

	fw.tier = PlayerFootworkState.Tier.NORMAL_STEP
	fw.recommended_action = &"walk_left"
	controller.sync_footwork(fw, 0.05)
	_assert_true(controller.get_current_action() == &"fh_drive_topspin",
		"Normal walking must not interrupt an active stroke lock")

	fw.tier = PlayerFootworkState.Tier.DIVE
	fw.recommended_action = &"dive_left"
	controller.sync_footwork(fw, 0.05)
	_assert_true(controller.get_current_action() == &"dive_left",
		"Urgent DIVE must immediately override stroke lock")

	controller.free()
	return true


func _test_strike_zone_visual_syncs() -> bool:
	var vis: StrikeZoneVisual = StrikeZoneVisual.new()
	var fw: PlayerFootworkState = PlayerFootworkSim.create_default(TableSpec.CourtSide.PLAYER)
	fw.stance = TableSpec.Stance.FOREHAND
	var fh_eval: StrikeReachEval = PlayerFootworkSim.evaluate_contact(fw, Vector3(fw.position_xz.x + 0.36, 0.92, fw.position_xz.y - 0.50))
	vis.sync_state(fw, fh_eval)

	var base_zone_col: Color = vis.get_strike_zone_color()
	var base_sweet_col: Color = vis.get_sweet_spot_color()
	_assert_true(base_zone_col.r > 0.90 and base_zone_col.g > 0.90 and base_zone_col.b > 0.90,
		"Balanced Strike Zone must render as faded white, got %s" % str(base_zone_col))
	_assert_true(base_sweet_col.g > 0.85 and base_sweet_col.g > base_sweet_col.r + 0.40 and base_sweet_col.g > base_sweet_col.b + 0.30,
		"Sweet Spot must render as faded green, got %s" % str(base_sweet_col))
	_assert_true(vis.get_strike_zone_offset_xz().x > 0.25,
		"Forehand Strike Zone must shift onto right wing (+X), got %.2f" % vis.get_strike_zone_offset_xz().x)

	fw.stance = TableSpec.Stance.BACKHAND
	var bh_eval: StrikeReachEval = PlayerFootworkSim.evaluate_contact(fw, Vector3(fw.position_xz.x - 0.30, 0.92, fw.position_xz.y - 0.50))
	vis.sync_state(fw, bh_eval)
	_assert_true(vis.get_strike_zone_offset_xz().x < -0.20,
		"Backhand Strike Zone must shift onto left wing (-X), got %.2f" % vis.get_strike_zone_offset_xz().x)

	fw.stance = TableSpec.Stance.PUSH
	var push_eval: StrikeReachEval = PlayerFootworkSim.evaluate_contact(fw, Vector3(fw.position_xz.x, 0.92, fw.position_xz.y - 0.54))
	vis.sync_state(fw, push_eval)
	_assert_true(absf(vis.get_strike_zone_offset_xz().x) < 0.05 and vis.get_strike_zone_radii_xz().x > fh_eval.strike_zone_radius_xz.x + 0.30,
		"Push Strike Zone must center on X and widen dual-side ellipse (radii=%s)" % str(vis.get_strike_zone_radii_xz()))
	_assert_true(vis.get_sweet_spot_radii_xz().x > fh_eval.sweet_spot_radius_xz.x + 0.20,
		"Push Sweet Spot must widen horizontally to cover both wings (radii=%s)" % str(vis.get_sweet_spot_radii_xz()))

	fw.stance = TableSpec.Stance.FOREHAND
	var eval: StrikeReachEval = PlayerFootworkSim.evaluate_contact(fw, Vector3(fw.position_xz.x + 0.36, 0.92, fw.position_xz.y - 0.50))
	vis.sync_state(fw, eval)

	_assert_true(vis.position.is_equal_approx(Vector3(fw.position_xz.x, 0.0, fw.position_xz.y)),
		"StrikeZoneVisual must track player XZ")
	_assert_true(is_equal_approx(vis.get_sweet_spot_radius(), PlayerFootworkSim.BASE_SWEET_SPOT_RADIUS),
		"Forehand sweet spot radius must match BASE_SWEET_SPOT_RADIUS, got %.2f" % vis.get_sweet_spot_radius())

	fw.tier = PlayerFootworkState.Tier.DIVE
	fw.balance = 0.25
	var dive_eval: StrikeReachEval = PlayerFootworkSim.evaluate_contact(fw, Vector3(fw.position_xz.x + 0.90, 0.92, fw.position_xz.y - 0.45))
	vis.sync_state(fw, dive_eval)
	_assert_true(vis.get_strike_zone_radii_xz().x > fh_eval.strike_zone_radius_xz.x * 1.40,
		"Dive must expand elliptical Strike Zone reach visually, got %s" % str(vis.get_strike_zone_radii_xz()))
	var danger_col: Color = vis.get_strike_zone_color()
	_assert_true(danger_col.r > 0.9 and danger_col.g < 0.45,
		"Low balance must shift Strike Zone to crimson warning")

	vis.free()
	return true


func _test_game_config_speed_levels() -> bool:
	var cfg: GameConfig = GameConfig.new()
	_assert_screenshot_defaults(cfg)
	_assert_true(is_equal_approx(cfg.time_scale(), 0.60), "Default game speed must run at 0.60x")
	_assert_true(is_equal_approx(GameConfig.time_scale_for_level(1), GameConfig.MIN_TIME_SCALE),
		"Speed level 1 must map to MIN_TIME_SCALE")
	_assert_true(is_equal_approx(GameConfig.time_scale_for_level(10), GameConfig.MAX_TIME_SCALE),
		"Speed level 10 must map to MAX_TIME_SCALE")
	_assert_true(is_equal_approx(cfg.move_speed_scale(), 1.30), "Default move speed must run at 1.30x")
	_assert_true(is_equal_approx(cfg.shot_speed_scale(GameConfig.ShotSpeedCategory.TOPSPIN), 1.0),
		"Default topspin speed must run at 1.00x")

	_assert_true(absf(cfg.ball_pace_scale() - 0.667) < 0.01, "Default ball pace must run at about 0.67x")
	_assert_true(is_equal_approx(GameConfig.ball_pace_scale_for_level(1), GameConfig.MIN_BALL_PACE_SCALE),
		"Ball pace level 1 must map to MIN_BALL_PACE_SCALE")
	_assert_true(is_equal_approx(GameConfig.ball_pace_scale_for_level(10), GameConfig.MAX_BALL_PACE_SCALE),
		"Ball pace level 10 must map to MAX_BALL_PACE_SCALE")

	var prev_spd: float = 0.0
	var prev_pace: float = 0.0
	var prev_move: float = 0.0
	var prev_shot: float = 0.0
	var prev_win: float = 9.0
	var prev_rise: float = 9.0
	for lvl: int in range(1, 11):
		var sc: float = GameConfig.time_scale_for_level(lvl)
		var bp: float = GameConfig.ball_pace_scale_for_level(lvl)
		var mv: float = GameConfig.move_speed_scale_for_level(lvl)
		var sh: float = GameConfig.shot_speed_scale_for_level(lvl)
		var win: float = GameConfig.timing_window_scale_for_level(lvl)
		var rise: float = GameConfig.early_rise_timing_mult_for_level(lvl)
		_assert_true(sc > prev_spd, "Game speed scale must increase monotonically at level %d" % lvl)
		_assert_true(bp > prev_pace, "Ball pace scale must increase monotonically at level %d" % lvl)
		_assert_true(mv > prev_move, "Move speed scale must increase monotonically at level %d" % lvl)
		_assert_true(sh > prev_shot, "Shot ball speed scale must increase monotonically at level %d" % lvl)
		_assert_true(win < prev_win, "Timing window scale must tighten monotonically at level %d" % lvl)
		_assert_true(rise < prev_rise, "Early rise timing mult must tighten monotonically at level %d" % lvl)
		prev_spd = sc
		prev_pace = bp
		prev_move = mv
		prev_shot = sh
		prev_win = win
		prev_rise = rise
	_assert_true(is_equal_approx(cfg.early_rise_timing_mult(), 0.32),
		"Default timing strictness must map early rise timing to 0.32x")
	_assert_true(cfg.set_speed_level(-5) == 1 and cfg.set_speed_level(42) == 10,
		"set_speed_level must clamp strictly to 1..10")
	_assert_true(cfg.adjust_speed_level(-3) == 7, "adjust_speed_level(-3) from 10 must yield 7")
	_assert_true(cfg.set_ball_pace_level(-3) == 1 and cfg.set_ball_pace_level(55) == 10,
		"set_ball_pace_level must clamp strictly to 1..10")
	_assert_true(cfg.adjust_ball_pace_level(-4) == 6, "adjust_ball_pace_level(-4) from 10 must yield 6")
	_assert_true(not cfg.set_auto_racket_angle(false) and not cfg.auto_racket_angle,
		"set_auto_racket_angle(false) must disable auto racket angle")
	_assert_true(cfg.set_move_speed_level(-2) == 1 and cfg.set_move_speed_level(99) == 10,
		"set_move_speed_level must clamp strictly to 1..10")
	_assert_true(cfg.adjust_move_speed_level(-4) == 6, "adjust_move_speed_level(-4) from 10 must yield 6")
	_assert_true(cfg.set_timing_strictness_level(0) == 1 and cfg.set_timing_strictness_level(20) == 10,
		"set_timing_strictness_level must clamp strictly to 1..10")
	_assert_true(cfg.adjust_timing_strictness_level(-2) == 8, "adjust_timing_strictness_level(-2) from 10 must yield 8")

	cfg.set_table_spin_impact(-0.5)
	cfg.set_racket_spin_impact(3.0)
	_assert_true(is_zero_approx(cfg.table_spin_impact) and is_equal_approx(cfg.racket_spin_impact, 2.5),
		"Spin impact values must clamp to the slider range")
	cfg.set_table_spin_impact(NAN)
	cfg.set_racket_spin_impact(INF)
	_assert_true(is_equal_approx(cfg.table_spin_impact, 2.5) and is_equal_approx(cfg.racket_spin_impact, 2.0),
		"Invalid spin impact values must restore their own defaults")
	cfg.set_table_spin_impact(0.50)
	cfg.set_racket_spin_impact(1.50)

	cfg.set_shot_speed_level(GameConfig.ShotSpeedCategory.TOPSPIN, 2)
	cfg.set_shot_speed_level(GameConfig.ShotSpeedCategory.SIDESPIN, 4)
	cfg.set_shot_speed_level(GameConfig.ShotSpeedCategory.CHOP, 5)
	cfg.set_shot_speed_level(GameConfig.ShotSpeedCategory.PUSH, 7)
	cfg.set_shot_speed_level(GameConfig.ShotSpeedCategory.FLAT_SMASH, 9)
	cfg.set_shot_speed_level(GameConfig.ShotSpeedCategory.SERVE, 10)

	var req_top: ShotRequest = ShotRequest.new()
	req_top.mode = TableSpec.ShotMode.DRIVE
	req_top.topspin_input = 0.90
	req_top.sidespin_input = 0.20
	var req_side: ShotRequest = ShotRequest.new()
	req_side.mode = TableSpec.ShotMode.DRIVE
	req_side.topspin_input = 0.20
	req_side.sidespin_input = -0.90
	var req_chop: ShotRequest = ShotRequest.new()
	req_chop.mode = TableSpec.ShotMode.CHOP
	var req_push: ShotRequest = ShotRequest.new()
	req_push.mode = TableSpec.ShotMode.PUSH
	var req_flat: ShotRequest = ShotRequest.new()
	req_flat.mode = TableSpec.ShotMode.FLAT_HIT

	_assert_true(is_equal_approx(cfg.ball_speed_mult_for_request(req_top, false), GameConfig.shot_speed_scale_for_level(2)),
		"Topspin Drive must route to TOPSPIN speed dial")
	_assert_true(is_equal_approx(cfg.ball_speed_mult_for_request(req_side, false), GameConfig.shot_speed_scale_for_level(4)),
		"Sidespin-dominant Drive must route to SIDESPIN speed dial")
	_assert_true(is_equal_approx(cfg.ball_speed_mult_for_request(req_chop, false), GameConfig.shot_speed_scale_for_level(5)),
		"CHOP must route to CHOP speed dial")
	_assert_true(is_equal_approx(cfg.ball_speed_mult_for_request(req_push, false), GameConfig.shot_speed_scale_for_level(7)),
		"PUSH must route to PUSH speed dial")
	_assert_true(is_equal_approx(cfg.ball_speed_mult_for_request(req_flat, false), GameConfig.shot_speed_scale_for_level(9)),
		"FLAT_HIT must route to FLAT_SMASH speed dial")
	_assert_true(is_equal_approx(cfg.ball_speed_mult_for_request(req_top, true), GameConfig.shot_speed_scale_for_level(10)),
		"Serve must route to SERVE speed dial regardless of mode")

	cfg.reset_defaults()
	_assert_screenshot_defaults(cfg)
	return true


func _assert_screenshot_defaults(cfg: GameConfig) -> void:
	_assert_true(cfg.speed_level == 5 and cfg.ball_pace_level == 5 and cfg.auto_racket_angle
		and cfg.move_speed_level == 8 and cfg.timing_strictness_level == 10,
		"Gameplay defaults must match the tested settings")
	var shot_levels := [cfg.topspin_speed_level, cfg.sidespin_speed_level, cfg.chop_speed_level,
		cfg.push_speed_level, cfg.flat_smash_speed_level, cfg.serve_speed_level]
	_assert_true(shot_levels == [7, 5, 6, 6, 8, 6], "Shot speed defaults must match the tested settings")
	_assert_true(is_equal_approx(cfg.table_spin_impact, 2.5) and is_equal_approx(cfg.racket_spin_impact, 2.0),
		"Spin impact defaults must match the tested settings")


func _test_table_tennis_sfx_streams() -> bool:
	var sfx: TableTennisSfx = TableTennisSfx.new()
	var names: PackedStringArray = sfx.get_stream_names()
	_assert_true(names.size() >= 11, "Expected >= 11 procedural SFX streams, got %d" % names.size())
	for n: String in names:
		var wav: AudioStreamWAV = sfx.get_stream(n)
		_assert_true(wav != null and wav.data.size() >= 2000, "SFX stream %s must have valid PCM data" % n)
	sfx.set_muted(true)
	_assert_true(sfx.is_muted(), "SFX mute toggle must update state")
	sfx.play_table_bounce(8.0, false)
	sfx.play_net_hit(true)
	sfx.play_shoe_squeak(0.8)
	sfx.free()
	return true


func _test_court_effects() -> bool:
	var fx: CourtEffects = CourtEffects.new()
	fx.update_ball_shadow(Vector3(0.20, TableSpec.TABLE_HEIGHT + 0.15, -0.50), true)
	_assert_true(absf(fx._shadow_disc.position.y - (TableSpec.TABLE_HEIGHT + 0.0024)) < 0.001,
		"Ball shadow over table must project onto table top")
	var low_scale: float = fx._shadow_disc.scale.x
	fx.update_ball_shadow(Vector3(0.20, TableSpec.TABLE_HEIGHT + 0.90, -0.50), true)
	_assert_true(fx._shadow_disc.scale.x > low_scale + 0.3,
		"Higher ball must widen shadow disc smoothly")
	fx.update_ball_shadow(Vector3(1.50, 0.65, 1.85), true)
	_assert_true(fx._shadow_disc.position.y < 0.01,
		"Ball outside table must project shadow onto court floor")

	fx.spawn_bounce_ripple(Vector3(0.10, TableSpec.TABLE_HEIGHT, -0.60), Color.ORANGE, Vector2(1.4, -0.5), false)
	var net_dummy: Node3D = Node3D.new()
	fx.trigger_net_vibration(1.0)
	fx.step_effects(0.05, net_dummy)
	_assert_true(absf(net_dummy.position.z) > 0.001, "Net vibration must displace net node when triggered")
	for _i: int in range(20):
		fx.step_effects(0.05, net_dummy)
	_assert_true(absf(net_dummy.position.z) < 0.0005, "Net vibration must decay back to zero")

	net_dummy.free()
	fx.free()
	return true


func _test_court_effects_contact_flash() -> bool:
	var fx: CourtEffects = CourtEffects.new()
	_assert_true(fx.get_active_contact_flash_count() == 0, "Contact flash pool must start inactive")

	var contact_pos: Vector3 = Vector3(0.22, 0.98, 1.15)
	var face_normal: Vector3 = Vector3(0.0, -0.34, -0.94).normalized()
	var racket_vel: Vector3 = Vector3(0.0, 9.5, -10.0)
	fx.spawn_contact_flash(contact_pos, face_normal, racket_vel, Color.ORANGE, true)
	_assert_true(fx.get_active_contact_flash_count() == 1, "spawn_contact_flash must activate 1 slot")

	var slot0: Dictionary = fx._contact_flashes[0]
	var root0: Node3D = slot0["root"] as Node3D
	var brush0: Node3D = slot0["brush_pivot"] as Node3D
	var normal_mat0: StandardMaterial3D = slot0["normal_mat"] as StandardMaterial3D
	_assert_true(root0.position.is_equal_approx(contact_pos), "Contact flash root must sit at contact_pos")
	_assert_true(root0.basis.y.normalized().dot(face_normal) > 0.999, "Contact flash +Y normal pointer must align strictly with face_normal")
	_assert_true(brush0.visible, "Tangential racket velocity must show brush arrow")
	_assert_true(normal_mat0.albedo_color.g > normal_mat0.albedo_color.r + 0.4,
		"Assist ON contact flash normal must use emerald-cyan tint")

	fx.spawn_contact_flash(Vector3(-0.18, 0.86, 1.25), Vector3(0.0, 0.30, -0.95).normalized(), Vector3(0.0, -6.5, -4.0), Color.CYAN, false)
	_assert_true(fx.get_active_contact_flash_count() == 2, "Second spawn_contact_flash must activate slot 2")
	var normal_mat1: StandardMaterial3D = fx._contact_flashes[1]["normal_mat"] as StandardMaterial3D
	_assert_true(normal_mat1.albedo_color.r > normal_mat1.albedo_color.b + 0.5,
		"Assist OFF contact flash normal must use warm amber tint")

	var initial_alpha: float = normal_mat0.albedo_color.a
	fx.step_effects(0.22)
	_assert_true(fx.get_active_contact_flash_count() == 2, "Contact flashes must stay active mid-lifetime")
	_assert_true(normal_mat0.albedo_color.a < initial_alpha * 0.5, "Contact flash must fade smoothly over lifetime")

	fx.step_effects(0.30)
	_assert_true(fx.get_active_contact_flash_count() == 0, "Contact flashes must expire and hide after lifetime")

	fx.free()
	return true


func _test_court_scoreboard() -> bool:
	var sb: CourtScoreboard = CourtScoreboard.new()
	var rs: RallyState = RallyState.new()
	rs.player_score = 10
	rs.opponent_score = 10
	rs.rally_hits = 8
	rs.server = TableSpec.CourtSide.OPPONENT
	sb.sync_match(rs, "Long-Pips Chopper", "1v1 AI Match", true)
	_assert_true(sb._score_label.text == "10  -  10", "Scoreboard must display exact score 10 - 10")
	_assert_true(sb._status_label.text.begins_with("DEUCE"), "10-10 must display DEUCE status")
	_assert_true(sb._serve_dot_ai.material_override == sb._dot_on_mat, "AI server dot must light up when AI serves")
	sb.sync_match(rs, "All-Round", "Showcase", false)
	_assert_true(sb._score_label.text == "LIVE", "Non-match mode must display LIVE badge")
	sb.free()
	return true


func _test_court_callouts() -> bool:
	var co: CourtCallouts = CourtCallouts.new()
	co.spawn("SWEET SPOT!", Vector3(0.0, 1.0, 1.0), Color.GOLD, 1.1)
	var lbl: Label3D = co._slots[0]["label"] as Label3D
	var start_y: float = lbl.position.y
	_assert_true(lbl.visible and lbl.text == "SWEET SPOT!", "spawn must display world-space callout")
	co.step_callouts(0.45)
	_assert_true(lbl.position.y > start_y + 0.15, "step_callouts must animate upward rise")
	co.step_callouts(0.70)
	_assert_true(not lbl.visible, "Callout must auto-hide after lifetime")
	co.set_enabled(false)
	co.spawn("BLOCKED", Vector3.ZERO, Color.RED)
	_assert_true(not (co._slots[1]["label"] as Label3D).visible, "Hardcore mode disable must suppress callouts")
	co.free()
	return true


func _test_spin_aura_describe_shot_and_spin() -> bool:
	var req_drive: ShotRequest = ShotRequest.new()
	req_drive.striker = TableSpec.CourtSide.OPPONENT
	req_drive.contact_position = Vector3(0.0, 0.98, -1.20)
	req_drive.incoming_velocity = Vector3(0.0, -0.3, -7.0)
	req_drive.target_xz = Vector2(0.0, 0.95)
	req_drive.mode = TableSpec.ShotMode.DRIVE
	req_drive.topspin_input = 0.90
	req_drive.sidespin_input = 0.95
	req_drive.stroke_speed = 0.72
	var res_drive: ShotResult = ShotSolver.solve(req_drive)
	var d_drive: Dictionary = SpinAura.describe_shot_and_spin(req_drive, res_drive, false)
	_assert_true(String(d_drive["shot_label"]) == "DRIVE" and String(d_drive["spin_label"]) == "TOP + RIGHT SIDE",
		"Compound topspin + right sidespin drive must report DRIVE | TOP + RIGHT SIDE, got %s" % String(d_drive["callout"]))

	var req_chop: ShotRequest = ShotRequest.new()
	req_chop.striker = TableSpec.CourtSide.OPPONENT
	req_chop.contact_position = Vector3(0.0, 0.92, -1.35)
	req_chop.incoming_velocity = Vector3(0.0, -0.4, -9.0)
	req_chop.incoming_spin = TableSpec.spin_for_travel_direction(260.0, 0.0, -1.0)
	req_chop.target_xz = Vector2(0.0, 0.95)
	req_chop.mode = TableSpec.ShotMode.CHOP
	req_chop.topspin_input = -1.0
	req_chop.stroke_speed = 0.80
	var res_chop: ShotResult = ShotSolver.solve(req_chop)
	var d_chop: Dictionary = SpinAura.describe_shot_and_spin(req_chop, res_chop, false)
	_assert_true(String(d_chop["callout"]) == "CHOP | HEAVY BACKSPIN",
		"Heavy chop must report CHOP | HEAVY BACKSPIN, got %s" % String(d_chop["callout"]))

	var req_short_push: ShotRequest = ShotRequest.new()
	req_short_push.striker = TableSpec.CourtSide.OPPONENT
	req_short_push.contact_position = Vector3(0.0, 0.92, -1.05)
	req_short_push.incoming_velocity = Vector3(0.0, -0.3, -4.5)
	req_short_push.incoming_spin = TableSpec.spin_for_travel_direction(-160.0, 0.0, -1.0)
	req_short_push.target_xz = Vector2(0.0, 0.55)
	req_short_push.mode = TableSpec.ShotMode.PUSH
	req_short_push.topspin_input = -0.80
	req_short_push.stroke_distance = 0.16
	req_short_push.stroke_speed = 0.55
	var res_short_push: ShotResult = ShotSolver.solve(req_short_push)
	var d_push: Dictionary = SpinAura.describe_shot_and_spin(req_short_push, res_short_push, false)
	_assert_true(String(d_push["shot_label"]) == "SHORT PUSH" and String(d_push["spin_label"]).contains("BACKSPIN"),
		"Short push must report SHORT PUSH with BACKSPIN, got %s" % String(d_push["callout"]))

	var req_smash: ShotRequest = ShotRequest.new()
	req_smash.striker = TableSpec.CourtSide.OPPONENT
	req_smash.contact_position = Vector3(0.0, TableSpec.TABLE_HEIGHT + 0.44, -0.95)
	req_smash.mode = TableSpec.ShotMode.FLAT_HIT
	req_smash.stroke_speed = 0.90
	var res_smash: ShotResult = ShotSolver.solve(req_smash)
	var d_smash: Dictionary = SpinAura.describe_shot_and_spin(req_smash, res_smash, false)
	_assert_true(String(d_smash["callout"]) == "KILL SMASH | NO SPIN / FLAT",
		"High smash must report KILL SMASH | NO SPIN / FLAT, got %s" % String(d_smash["callout"]))

	var req_srv: ShotRequest = ShotRequest.new()
	req_srv.striker = TableSpec.CourtSide.OPPONENT
	req_srv.mode = TableSpec.ShotMode.DRIVE
	req_srv.topspin_input = 0.0
	req_srv.sidespin_input = 0.95
	req_srv.stroke_distance = 0.34
	req_srv.stroke_speed = 0.80
	var res_srv: ShotResult = ShotSolver.solve_serve(req_srv)
	var d_srv: Dictionary = SpinAura.describe_shot_and_spin(req_srv, res_srv, true)
	_assert_true(String(d_srv["callout"]) == "SERVE (PENDULUM) | RIGHT SIDE",
		"Right-sidespin pendulum serve must report SERVE (PENDULUM) | RIGHT SIDE, got %s" % String(d_srv["callout"]))
	return true


func _test_showcase_presets_1_to_9() -> bool:
	var cfg: GameConfig = GameConfig.new()
	var rubber: RubberProfile = RubberProfile.create(RubberProfile.Archetype.ALL_ROUND)
	for pid: int in range(1, 10):
		var data: Dictionary = SpinVisualizer.build_showcase_preset_request(pid, rubber, true, cfg)
		var req: ShotRequest = data["request"] as ShotRequest
		var res: ShotResult = ShotSolver.solve(req)
		var speed: float = res.launch_velocity.length()
		_assert_true(speed > 3.5 and res.launch_velocity.z < -2.0,
			"Preset %d must launch forward toward opponent (speed=%.2f, vz=%.2f)" % [pid, speed, res.launch_velocity.z])
		_assert_true(absf(res.face_normal.length() - 1.0) < 1e-3 and res.face_normal.z < -0.2,
			"Preset %d must produce a unit forward face_normal, got %s" % [pid, str(res.face_normal)])
		_assert_true(res.assist_used, "Preset %d with Auto Racket Angle ON must set assist_used" % pid)
		if pid <= 8:
			var ball: BallState = BallState.new()
			ball.position = req.contact_position
			ball.velocity = res.launch_velocity
			ball.spin = res.launch_spin
			ball.last_hit_by = TableSpec.CourtSide.PLAYER
			var flight: Dictionary = BallPhysics.simulate_until_first_bounce(ball, 2.5, TableSpec.FIXED_DT)
			var landed_opp: bool = (
				not bool(flight["hit_net"])
				and bool(flight["bounced_on_table"])
				and flight["bounced_side"] == TableSpec.CourtSide.OPPONENT
			)
			_assert_true(landed_opp, "Preset %d (%s) must land cleanly on opponent table" % [pid, String(data["name"])])
		if pid == 2:
			var chop_spin: float = TableSpec.topspin_along_travel(res.launch_spin, -1.0)
			_assert_true(chop_spin < -250.0, "Preset 2 heavy chop must generate strong backspin, got %.1f rad/s" % chop_spin)
		if pid == 8:
			_assert_true(res.is_smash and speed >= 21.0,
				"Preset 8 Kill Smash must trigger smash at >= 21 m/s, got %.2f m/s" % speed)
		if pid == 9:
			_assert_true(res.quality == TableSpec.ShotQuality.OFF_BALANCE_POPUP,
				"Preset 9 must produce OFF_BALANCE_POPUP quality")
	return true
