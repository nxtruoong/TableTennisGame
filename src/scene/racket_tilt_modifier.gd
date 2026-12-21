class_name RacketTiltModifier
extends SkeletonModifier3D

enum BlendMode {
	ADDITIVE,
	OVERRIDE,
}

@export var bone_name: String = "RacketTilt"
@export var blend_mode: BlendMode = BlendMode.ADDITIVE
@export var target_tilt_degrees: Vector3 = Vector3.ZERO
@export_range(0.0, 1.0) var override_weight: float = 1.0
@export var smooth_speed: float = 18.0

var current_tilt_degrees: Vector3 = Vector3.ZERO


func _process(delta: float) -> void:
	var weight: float = clampf(1.0 - exp(-smooth_speed * maxf(delta, 0.0)), 0.0, 1.0)
	current_tilt_degrees = current_tilt_degrees.lerp(target_tilt_degrees, weight)


func _process_modification() -> void:
	var skeleton: Skeleton3D = _resolve_skeleton()
	if skeleton == null:
		return
	var bone_idx: int = skeleton.find_bone(bone_name)
	if bone_idx < 0:
		return
	var blend: float = clampf(override_weight, 0.0, 1.0)
	if blend <= 0.0:
		return
	var base_quat: Quaternion = skeleton.get_bone_pose_rotation(bone_idx)
	var tilt_quat: Quaternion = RacketTiltSolver.degrees_to_quaternion(current_tilt_degrees)
	var target_quat: Quaternion = (base_quat * tilt_quat).normalized() if blend_mode == BlendMode.ADDITIVE else tilt_quat
	if blend >= 1.0:
		skeleton.set_bone_pose_rotation(bone_idx, target_quat)
		return
	skeleton.set_bone_pose_rotation(bone_idx, base_quat.slerp(target_quat, blend))


func apply_tilt_immediate(tilt_deg: Vector3, weight: float = 1.0, mode: BlendMode = blend_mode) -> void:
	blend_mode = mode
	target_tilt_degrees = tilt_deg
	current_tilt_degrees = tilt_deg
	override_weight = clampf(weight, 0.0, 1.0)
	if _resolve_skeleton() != null:
		_process_modification()


func _resolve_skeleton() -> Skeleton3D:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton != null:
		return skeleton
	return get_parent() as Skeleton3D
