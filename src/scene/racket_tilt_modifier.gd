class_name RacketTiltModifier
extends SkeletonModifier3D

enum BlendMode {
	ADDITIVE,
	OVERRIDE,
}

const RACKET_FOREHAND_LOCAL_NORMAL: Vector3 = Vector3(0.0, 0.0, 1.0)
const RACKET_BACKHAND_LOCAL_NORMAL: Vector3 = Vector3(0.0, 0.0, -1.0)
const RACKET_BLADE_CENTER_LOCAL: Vector3 = Vector3(0.0, 0.132, 0.0)
const _FALLBACK_ELBOW_POLE_SKEL: Vector3 = Vector3(-0.65, -0.60, -0.45)

@export var bone_name: String = "RacketTilt"
@export var blend_mode: BlendMode = BlendMode.ADDITIVE
@export var target_tilt_degrees: Vector3 = Vector3.ZERO
@export_range(0.0, 1.0) var override_weight: float = 1.0
@export var smooth_speed: float = 18.0

var current_tilt_degrees: Vector3 = Vector3.ZERO

var _contact_active: bool = false
var _contact_world_pos: Vector3 = Vector3.ZERO
var _contact_face_normal_world: Vector3 = Vector3(0.0, 0.0, -1.0)
var _contact_is_backhand: bool = false
var _contact_hold_sec: float = 0.07
var _contact_fade_sec: float = 0.24
var _contact_elapsed: float = 0.0
var _contact_weight: float = 0.0
var _time_scale: float = 1.0
var _has_cached_racket_pose: bool = false
var _cached_racket_skel_pose: Transform3D = Transform3D.IDENTITY


func _process(delta: float) -> void:
	var dt: float = maxf(delta, 0.0) * _time_scale
	var weight: float = clampf(1.0 - exp(-smooth_speed * dt), 0.0, 1.0)
	current_tilt_degrees = current_tilt_degrees.lerp(target_tilt_degrees, weight)
	_step_contact_pose(dt)


func _step_contact_pose(dt: float) -> void:
	if not _contact_active:
		_contact_weight = 0.0
		return
	_contact_elapsed += maxf(dt, 0.0)
	if _contact_elapsed <= _contact_hold_sec:
		_contact_weight = 1.0
		return
	var fade_u: float = clampf((_contact_elapsed - _contact_hold_sec) / _contact_fade_sec, 0.0, 1.0)
	var smooth_u: float = fade_u * fade_u * (3.0 - 2.0 * fade_u)
	_contact_weight = 1.0 - smooth_u
	if fade_u >= 1.0:
		_contact_active = false
		_contact_weight = 0.0


func _process_modification() -> void:
	var skeleton: Skeleton3D = _resolve_skeleton()
	if skeleton == null:
		return
	var bone_idx: int = skeleton.find_bone(bone_name)
	if bone_idx < 0:
		return

	var blend: float = clampf(override_weight, 0.0, 1.0)
	if blend > 0.0:
		var base_quat: Quaternion = skeleton.get_bone_pose_rotation(bone_idx)
		var tilt_quat: Quaternion = RacketTiltSolver.degrees_to_quaternion(current_tilt_degrees)
		var target_quat: Quaternion = (base_quat * tilt_quat).normalized() if blend_mode == BlendMode.ADDITIVE else tilt_quat
		if blend >= 1.0:
			skeleton.set_bone_pose_rotation(bone_idx, target_quat)
		else:
			skeleton.set_bone_pose_rotation(bone_idx, base_quat.slerp(target_quat, blend))

	if _contact_weight > 0.0001:
		_apply_contact_pose(skeleton, bone_idx, _contact_weight)

	_cached_racket_skel_pose = compute_bone_global_pose(skeleton, bone_idx)
	_has_cached_racket_pose = true


func apply_tilt_immediate(tilt_deg: Vector3, weight: float = 1.0, mode: BlendMode = blend_mode) -> void:
	clear_contact_pose()
	blend_mode = mode
	target_tilt_degrees = tilt_deg
	current_tilt_degrees = tilt_deg
	override_weight = clampf(weight, 0.0, 1.0)
	if _resolve_skeleton() != null:
		_process_modification()


func trigger_contact_pose(
	contact_world_pos: Vector3,
	face_normal_world: Vector3,
	is_backhand: bool,
	hold_sec: float = 0.07,
	fade_sec: float = 0.24
) -> void:
	if face_normal_world.length_squared() <= 1e-6:
		clear_contact_pose()
		return
	_contact_active = true
	_contact_world_pos = contact_world_pos
	_contact_face_normal_world = face_normal_world.normalized()
	_contact_is_backhand = is_backhand
	_contact_hold_sec = maxf(hold_sec, 0.0)
	_contact_fade_sec = maxf(fade_sec, 0.001)
	_contact_elapsed = 0.0
	_contact_weight = 1.0


func clear_contact_pose() -> void:
	_contact_active = false
	_contact_elapsed = 0.0
	_contact_weight = 0.0


func apply_contact_pose_immediate() -> void:
	if _resolve_skeleton() != null:
		_process_modification()


func get_contact_pose_weight() -> float:
	return _contact_weight


func set_time_scale(scale: float) -> void:
	_time_scale = maxf(scale, 0.0)


func invalidate_cached_racket_pose() -> void:
	_has_cached_racket_pose = false


func get_racket_world_transform() -> Transform3D:
	var skeleton: Skeleton3D = _resolve_skeleton()
	if skeleton == null:
		return Transform3D.IDENTITY
	var bone_idx: int = skeleton.find_bone(bone_name)
	if bone_idx < 0:
		return get_node_world_transform(skeleton)
	if skeleton.is_inside_tree() and _has_cached_racket_pose:
		return get_node_world_transform(skeleton) * _cached_racket_skel_pose
	return get_node_world_transform(skeleton) * compute_bone_global_pose(skeleton, bone_idx)


func _apply_contact_pose(skeleton: Skeleton3D, tilt_idx: int, weight: float) -> void:
	var skel_world: Transform3D = get_node_world_transform(skeleton)
	var skel_world_inv: Transform3D = skel_world.affine_inverse()
	var target_blade_skel: Vector3 = skel_world_inv * _contact_world_pos
	var target_normal_skel: Vector3 = (skel_world_inv.basis * _contact_face_normal_world).normalized()
	if target_normal_skel.length_squared() <= 1e-6:
		return

	var ua_idx: int = skeleton.find_bone("UpperArm.R")
	var fa_idx: int = skeleton.find_bone("Forearm.R")
	var hand_idx: int = skeleton.find_bone("Hand.R")

	if ua_idx >= 0 and fa_idx >= 0 and hand_idx >= 0:
		var base_ua_q: Quaternion = skeleton.get_bone_pose_rotation(ua_idx)
		var base_fa_q: Quaternion = skeleton.get_bone_pose_rotation(fa_idx)
		var base_tilt_q: Quaternion = skeleton.get_bone_pose_rotation(tilt_idx)

		var gp_ua: Transform3D = compute_bone_global_pose(skeleton, ua_idx)
		var gp_fa: Transform3D = compute_bone_global_pose(skeleton, fa_idx)
		var gp_hand: Transform3D = compute_bone_global_pose(skeleton, hand_idx)
		var gp_tilt: Transform3D = compute_bone_global_pose(skeleton, tilt_idx)

		var p_sh: Vector3 = gp_ua.origin
		var p_el: Vector3 = gp_fa.origin
		var p_wr: Vector3 = gp_hand.origin
		var p_blade: Vector3 = gp_tilt * RACKET_BLADE_CENTER_LOCAL

		var wr_to_blade_len: float = clampf((p_blade - p_wr).length(), 0.14, 0.25)
		var sh_to_target: Vector3 = target_blade_skel - p_sh
		var initial_dir: Vector3 = sh_to_target.normalized() if sh_to_target.length_squared() > 1e-6 else Vector3(0.0, 0.0, 1.0)
		var target_wr: Vector3 = target_blade_skel - initial_dir * wr_to_blade_len
		var best_rots: Array[Quaternion] = [base_ua_q, base_fa_q]

		for iter: int in range(4):
			skeleton.set_bone_pose_rotation(ua_idx, base_ua_q)
			skeleton.set_bone_pose_rotation(fa_idx, base_fa_q)
			skeleton.set_bone_pose_rotation(tilt_idx, base_tilt_q)

			best_rots = _solve_two_bone_arm_rotations(
				skeleton, ua_idx, fa_idx, hand_idx, base_ua_q, base_fa_q, p_sh, p_el, p_wr, target_wr
			)
			skeleton.set_bone_pose_rotation(ua_idx, best_rots[0])
			skeleton.set_bone_pose_rotation(fa_idx, best_rots[1])
			skeleton.set_bone_pose_rotation(tilt_idx, base_tilt_q)
			_align_racket_face_normal(skeleton, tilt_idx, target_normal_skel, 1.0)

			var gp_tilt_iter: Transform3D = compute_bone_global_pose(skeleton, tilt_idx)
			var err: Vector3 = target_blade_skel - (gp_tilt_iter * RACKET_BLADE_CENTER_LOCAL)
			if err.length_squared() < 0.0001 or iter == 3:
				break
			target_wr += err * 0.65

		skeleton.set_bone_pose_rotation(ua_idx, base_ua_q.slerp(best_rots[0], weight).normalized())
		skeleton.set_bone_pose_rotation(fa_idx, base_fa_q.slerp(best_rots[1], weight).normalized())
		skeleton.set_bone_pose_rotation(tilt_idx, base_tilt_q)

	_align_racket_face_normal(skeleton, tilt_idx, target_normal_skel, weight)


func _solve_two_bone_arm_rotations(
	skeleton: Skeleton3D,
	ua_idx: int,
	fa_idx: int,
	hand_idx: int,
	base_ua_q: Quaternion,
	base_fa_q: Quaternion,
	p_sh: Vector3,
	p_el: Vector3,
	p_wr: Vector3,
	target_wr: Vector3
) -> Array[Quaternion]:
	var l1: float = p_sh.distance_to(p_el)
	var l2: float = p_el.distance_to(p_wr)
	if l1 < 0.05 or l2 < 0.05:
		return [base_ua_q, base_fa_q]

	var v1_cur: Vector3 = (p_el - p_sh) / l1
	var to_target: Vector3 = target_wr - p_sh
	var dist: float = to_target.length()
	var dir_t: Vector3 = (to_target / dist) if dist > 1e-5 else v1_cur
	var min_d: float = absf(l1 - l2) + 0.045
	var max_d: float = (l1 + l2) * 0.965
	var d: float = clampf(dist, min_d, max_d)

	var cur_el_rel: Vector3 = p_el - p_sh
	var bend_dir: Vector3 = cur_el_rel - dir_t * cur_el_rel.dot(dir_t)
	var fallback_bend: Vector3 = _FALLBACK_ELBOW_POLE_SKEL - dir_t * _FALLBACK_ELBOW_POLE_SKEL.dot(dir_t)
	if fallback_bend.length_squared() < 1e-5:
		fallback_bend = Vector3.DOWN - dir_t * Vector3.DOWN.dot(dir_t)
	if fallback_bend.length_squared() < 1e-5:
		fallback_bend = Vector3.LEFT
	fallback_bend = fallback_bend.normalized()

	if bend_dir.length() < 0.03:
		bend_dir = fallback_bend
	else:
		var bend_norm: Vector3 = bend_dir.normalized()
		var stab: float = clampf((0.08 - bend_dir.length()) / 0.05, 0.0, 1.0)
		var blended: Vector3 = bend_norm.lerp(fallback_bend, stab * 0.65)
		bend_dir = blended.normalized() if blended.length_squared() > 1e-6 else fallback_bend

	var cos_a: float = clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var sin_a: float = sqrt(maxf(0.0, 1.0 - cos_a * cos_a))
	var desired_el: Vector3 = p_sh + dir_t * (l1 * cos_a) + bend_dir * (l1 * sin_a)
	var desired_wr: Vector3 = p_sh + dir_t * d
	var v1_des: Vector3 = (desired_el - p_sh).normalized()
	var v2_des: Vector3 = (desired_wr - desired_el).normalized()

	var q1_skel: Quaternion = _quat_from_to(v1_cur, v1_des, bend_dir)
	var ua_parent_idx: int = skeleton.get_bone_parent(ua_idx)
	var q_ua_parent: Quaternion = (
		compute_bone_global_pose(skeleton, ua_parent_idx).basis.get_rotation_quaternion()
		if ua_parent_idx >= 0
		else Quaternion.IDENTITY
	)
	var target_ua_q: Quaternion = (q_ua_parent.inverse() * q1_skel * q_ua_parent * base_ua_q).normalized()

	skeleton.set_bone_pose_rotation(ua_idx, target_ua_q)
	skeleton.set_bone_pose_rotation(fa_idx, base_fa_q)

	var gp_fa_after: Transform3D = compute_bone_global_pose(skeleton, fa_idx)
	var gp_hand_after: Transform3D = compute_bone_global_pose(skeleton, hand_idx)
	var v2_after_vec: Vector3 = gp_hand_after.origin - gp_fa_after.origin
	if v2_after_vec.length_squared() < 1e-6:
		return [target_ua_q, base_fa_q]
	var v2_after: Vector3 = v2_after_vec.normalized()

	var q2_skel: Quaternion = _quat_from_to(v2_after, v2_des, bend_dir)
	var fa_parent_idx: int = skeleton.get_bone_parent(fa_idx)
	var q_fa_parent: Quaternion = (
		compute_bone_global_pose(skeleton, fa_parent_idx).basis.get_rotation_quaternion()
		if fa_parent_idx >= 0
		else Quaternion.IDENTITY
	)
	var target_fa_q: Quaternion = (q_fa_parent.inverse() * q2_skel * q_fa_parent * base_fa_q).normalized()
	return [target_ua_q, target_fa_q]


func _align_racket_face_normal(
	skeleton: Skeleton3D,
	tilt_idx: int,
	target_normal_skel: Vector3,
	weight: float
) -> void:
	var gp_tilt: Transform3D = compute_bone_global_pose(skeleton, tilt_idx)
	var local_normal: Vector3 = RACKET_BACKHAND_LOCAL_NORMAL if _contact_is_backhand else RACKET_FOREHAND_LOCAL_NORMAL
	var cur_normal_skel: Vector3 = (gp_tilt.basis * local_normal).normalized()
	var shaft_axis: Vector3 = gp_tilt.basis.y.normalized()
	var q_face_skel: Quaternion = _quat_from_to(cur_normal_skel, target_normal_skel, shaft_axis)

	var tilt_parent_idx: int = skeleton.get_bone_parent(tilt_idx)
	var q_tilt_parent: Quaternion = (
		compute_bone_global_pose(skeleton, tilt_parent_idx).basis.get_rotation_quaternion()
		if tilt_parent_idx >= 0
		else Quaternion.IDENTITY
	)
	var cur_tilt_q: Quaternion = skeleton.get_bone_pose_rotation(tilt_idx)
	var target_tilt_q: Quaternion = (q_tilt_parent.inverse() * q_face_skel * q_tilt_parent * cur_tilt_q).normalized()
	if weight >= 1.0:
		skeleton.set_bone_pose_rotation(tilt_idx, target_tilt_q)
		return
	skeleton.set_bone_pose_rotation(tilt_idx, cur_tilt_q.slerp(target_tilt_q, weight).normalized())


static func _quat_from_to(from_dir: Vector3, to_dir: Vector3, fallback_axis: Vector3 = Vector3.UP) -> Quaternion:
	var f: Vector3 = from_dir.normalized()
	var t: Vector3 = to_dir.normalized()
	var d: float = clampf(f.dot(t), -1.0, 1.0)
	if d > 0.999999:
		return Quaternion.IDENTITY
	if d < -0.999999:
		var axis: Vector3 = fallback_axis - f * fallback_axis.dot(f)
		if axis.length_squared() < 1e-6:
			axis = Vector3.UP.cross(f)
			if axis.length_squared() < 1e-6:
				axis = Vector3.RIGHT.cross(f)
		return Quaternion(axis.normalized(), PI)
	var cross: Vector3 = f.cross(t)
	var q: Quaternion = Quaternion(cross.x, cross.y, cross.z, 1.0 + d)
	return q.normalized()


static func compute_bone_global_pose(skeleton: Skeleton3D, bone_idx: int) -> Transform3D:
	var xf: Transform3D = Transform3D.IDENTITY
	var cur: int = bone_idx
	while cur >= 0:
		xf = skeleton.get_bone_pose(cur) * xf
		cur = skeleton.get_bone_parent(cur)
	return xf


static func get_node_world_transform(node: Node3D) -> Transform3D:
	if node == null:
		return Transform3D.IDENTITY
	if node.is_inside_tree():
		return node.global_transform
	var xf: Transform3D = Transform3D.IDENTITY
	var cur: Node = node
	while cur is Node3D:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _resolve_skeleton() -> Skeleton3D:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton != null:
		return skeleton
	return get_parent() as Skeleton3D
