import bmesh
import bpy
import math
import mathutils
import os
import sys

REPO_ROOT = r"d:\TableTennisProject"
HUMAN_GLB = os.path.join(REPO_ROOT, "simple_male_humanoid_body_-_by_jeanx.glb")
RACKET_GLB = os.path.join(REPO_ROOT, "joola_rosskopf_table_tennis_racket_free.glb")
OUT_GLB = os.path.join(REPO_ROOT, "assets", "characters", "player_rigged.glb")
OUT_BLEND = os.path.join(REPO_ROOT, "tools", "blender", "player_rigged.blend")
PREVIEW_DIR = None
for i, arg in enumerate(sys.argv):
    if arg == "--preview-dir" and i + 1 < len(sys.argv):
        PREVIEW_DIR = sys.argv[i + 1]

RACKET_TARGET_LENGTH = 0.255
FPS = 30


def d2r(deg):
    return math.radians(deg)


def vec(t):
    return mathutils.Vector(t)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS


def import_and_clean_human():
    bpy.ops.import_scene.gltf(filepath=HUMAN_GLB)
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    assert len(meshes) == 1, f"Expected 1 human mesh, found {len(meshes)}"
    human = meshes[0]

    bpy.ops.object.select_all(action="DESELECT")
    human.select_set(True)
    bpy.context.view_layer.objects.active = human
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")

    for obj in list(bpy.data.objects):
        if obj != human:
            bpy.data.objects.remove(obj, do_unlink=True)

    human.name = "PlayerBody"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Weld split seam vertices on shoulders/hips/wrists/ankles so limbs never tear during deformation.
    bm = bmesh.new()
    bm.from_mesh(human.data)
    before_v = len(bm.verts)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.003)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(human.data)
    bm.free()
    human.data.update()
    after_v = len(human.data.vertices)
    print(f"WELDED HUMAN SEAMS: {before_v} -> {after_v} verts")

    zs = [v.co.z for v in human.data.vertices]
    z_min = min(zs)
    if abs(z_min) > 1e-5:
        human.location.z = -z_min
        bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)

    for poly in human.data.polygons:
        poly.use_smooth = True

    if human.data.materials:
        mat = human.data.materials[0]
        if mat and mat.node_tree:
            bsdf = mat.node_tree.nodes.get("Principled BSDF")
            if bsdf:
                bsdf.inputs["Base Color"].default_value = (0.76, 0.78, 0.82, 1.0)
                bsdf.inputs["Roughness"].default_value = 0.58

    return human


def import_and_normalize_racket():
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=RACKET_GLB)
    imported = [o for o in bpy.data.objects if o not in before]
    racket_meshes = [o for o in imported if o.type == "MESH"]
    assert len(racket_meshes) > 0, "No racket meshes imported"

    bpy.ops.object.select_all(action="DESELECT")
    for m in racket_meshes:
        m.select_set(True)
    bpy.context.view_layer.objects.active = racket_meshes[0]
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")

    for obj in imported:
        if obj not in racket_meshes:
            bpy.data.objects.remove(obj, do_unlink=True)

    bpy.ops.object.select_all(action="DESELECT")
    for m in racket_meshes:
        m.select_set(True)
    bpy.context.view_layer.objects.active = racket_meshes[0]
    bpy.ops.object.join()

    racket = bpy.context.view_layer.objects.active
    racket.name = "JoolaRacket"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    verts = [v.co for v in racket.data.vertices]
    xs = [v.x for v in verts]
    ys = [v.y for v in verts]
    zs = [v.z for v in verts]
    raw_height = max(zs) - min(zs)
    scale_factor = RACKET_TARGET_LENGTH / raw_height

    cx = 0.5 * (min(xs) + max(xs))
    cy = 0.5 * (min(ys) + max(ys))
    grip_z = min(zs) + raw_height * 0.20

    for v in racket.data.vertices:
        v.co.x = (v.co.x - cx) * scale_factor
        v.co.y = (v.co.y - cy) * scale_factor
        v.co.z = (v.co.z - grip_z) * scale_factor
    racket.data.update()

    # Map normalized racket (+Z = tip, -Y = RED forehand face, +X = blade width)
    # onto RacketTilt bone local frame (+Y = tip, +Z = RED forehand face, +X = blade width).
    rot_m = mathutils.Matrix.Rotation(d2r(-90.0), 4, "X")
    for v in racket.data.vertices:
        v.co = rot_m @ v.co
        v.co.z += 0.012
    racket.data.update()
    return racket


def build_armature():
    arm_data = bpy.data.armatures.new("PlayerRigData")
    arm_data.display_type = "STICK"
    arm_obj = bpy.data.objects.new("PlayerRig", arm_data)
    bpy.context.scene.collection.objects.link(arm_obj)

    bpy.ops.object.select_all(action="DESELECT")
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")

    eb = arm_data.edit_bones
    z_off = 0.0083

    def add_bone(name, head, tail, parent=None, connect=False, deform=True, roll_axis=None):
        b = eb.new(name)
        b.head = vec(head)
        b.tail = vec(tail)
        b.use_deform = deform
        if roll_axis is not None:
            b.align_roll(vec(roll_axis))
        if parent is not None:
            b.parent = eb[parent]
            b.use_connect = connect
        return b

    # Character faces -Y, up is +Z, character RIGHT is -X, character LEFT is +X.
    add_bone("Root", (0.0, 0.0, 0.0), (0.0, -0.18, 0.0), parent=None, deform=False, roll_axis=(0, 0, 1))
    add_bone("Hips", (0.0, 0.005, 0.935 + z_off), (0.0, 0.005, 1.045 + z_off), parent="Root", roll_axis=(0, -1, 0))
    add_bone("Spine", (0.0, 0.005, 1.045 + z_off), (0.0, 0.015, 1.225 + z_off), parent="Hips", connect=True, roll_axis=(0, -1, 0))
    add_bone("Chest", (0.0, 0.015, 1.225 + z_off), (0.0, 0.030, 1.455 + z_off), parent="Spine", connect=True, roll_axis=(0, -1, 0))
    add_bone("Neck", (0.0, 0.030, 1.455 + z_off), (0.0, 0.050, 1.575 + z_off), parent="Chest", connect=True, roll_axis=(0, -1, 0))
    add_bone("Head", (0.0, 0.050, 1.575 + z_off), (0.0, 0.025, 1.835 + z_off), parent="Neck", connect=True, roll_axis=(0, -1, 0))

    for side, sx in [("R", -1.0), ("L", 1.0)]:
        add_bone(f"Thigh.{side}", (sx * 0.082, 0.000, 0.915 + z_off), (sx * 0.072, 0.032, 0.512 + z_off), parent="Hips", roll_axis=(0, -1, 0))
        add_bone(f"Shin.{side}", (sx * 0.072, 0.032, 0.512 + z_off), (sx * 0.068, 0.058, 0.115 + z_off), parent=f"Thigh.{side}", connect=True, roll_axis=(0, -1, 0))
        add_bone(f"Foot.{side}", (sx * 0.068, 0.058, 0.115 + z_off), (sx * 0.072, -0.080, 0.028 + z_off), parent=f"Shin.{side}", connect=True, roll_axis=(0, 0, 1))
        add_bone(f"Toe.{side}", (sx * 0.072, -0.080, 0.028 + z_off), (sx * 0.072, -0.155, 0.020 + z_off), parent=f"Foot.{side}", connect=True, roll_axis=(0, 0, 1))

    for side, sx in [("R", -1.0), ("L", 1.0)]:
        add_bone(f"Clavicle.{side}", (sx * 0.035, 0.030, 1.415 + z_off), (sx * 0.185, 0.048, 1.430 + z_off), parent="Chest", roll_axis=(0, -1, 0))
        add_bone(f"UpperArm.{side}", (sx * 0.185, 0.048, 1.430 + z_off), (sx * 0.312, 0.018, 1.190 + z_off), parent=f"Clavicle.{side}", connect=True, roll_axis=(0, -1, 0))
        add_bone(f"Forearm.{side}", (sx * 0.312, 0.018, 1.190 + z_off), (sx * 0.405, -0.058, 0.990 + z_off), parent=f"UpperArm.{side}", connect=True, roll_axis=(0, -1, 0))
        add_bone(f"Hand.{side}", (sx * 0.405, -0.058, 0.990 + z_off), (sx * 0.442, -0.085, 0.900 + z_off), parent=f"Forearm.{side}", connect=True, roll_axis=(-sx, 0, 0))
        if side == "R":
            add_bone("IndexFinger.R", (-0.436, -0.128, 0.905 + z_off), (-0.445, -0.146, 0.815 + z_off), parent="Hand.R", connect=False, roll_axis=(1, 0, 0))
            add_bone("Fingers.R", (-0.445, -0.068, 0.896 + z_off), (-0.450, -0.055, 0.805 + z_off), parent="Hand.R", connect=False, roll_axis=(1, 0, 0))
        else:
            add_bone("Fingers.L", (0.442, -0.085, 0.900 + z_off), (0.448, -0.088, 0.805 + z_off), parent="Hand.L", connect=True, roll_axis=(-1, 0, 0))
        add_bone(f"Thumb.{side}", (sx * 0.415, -0.105, 0.955 + z_off), (sx * 0.402, -0.178, 0.918 + z_off), parent=f"Hand.{side}", connect=False, roll_axis=(-sx, 0, 0))

    # RacketGrip sits directly inside the right palm crease; handle runs through palm and blade extends forward-down along thumb/index web.
    grip_head = vec((-0.412, -0.094, 0.906 + z_off))
    grip_dir = vec((0.06, -0.92, -0.38)).normalized()
    add_bone("RacketGrip", grip_head, grip_head + grip_dir * 0.08, parent="Hand.R", connect=False, deform=False, roll_axis=(1, 0, 0))
    add_bone("RacketTilt", grip_head, grip_head + grip_dir * 0.14, parent="RacketGrip", connect=False, deform=False, roll_axis=(1, 0, 0))

    bpy.ops.object.mode_set(mode="OBJECT")
    return arm_obj


def skin_human_to_armature(human, arm_obj):
    bpy.ops.object.select_all(action="DESELECT")
    human.select_set(True)
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")

    deform_bones = [b for b in arm_obj.data.bones if b.use_deform]
    vg_by_name = {vg.name: vg for vg in human.vertex_groups}
    unweighted = 0
    for v in human.data.vertices:
        if sum(g.weight for g in v.groups) < 1e-4:
            unweighted += 1
            best_bone = min(deform_bones, key=lambda b: (v.co - 0.5 * (b.head_local + b.tail_local)).length)
            if best_bone.name not in vg_by_name:
                vg_by_name[best_bone.name] = human.vertex_groups.new(name=best_bone.name)
            vg_by_name[best_bone.name].add([v.index], 1.0, "REPLACE")

    bpy.ops.object.select_all(action="DESELECT")
    human.select_set(True)
    bpy.context.view_layer.objects.active = human
    bpy.ops.object.mode_set(mode="WEIGHT_PAINT")
    bpy.ops.object.vertex_group_smooth(group_select_mode="ALL", factor=0.45, repeat=2, expand=0.0)
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
    bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)
    print(f"SKINNING COMPLETE: verts={len(human.data.vertices)}, rescued_unweighted={unweighted}, groups={len(human.vertex_groups)}")


def attach_racket_to_rig(racket, arm_obj):
    bone = arm_obj.data.bones["RacketTilt"]
    racket.matrix_world = arm_obj.matrix_world @ bone.matrix_local

    bpy.ops.object.select_all(action="DESELECT")
    racket.select_set(True)
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    arm_obj.data.bones.active = bone
    bpy.ops.object.parent_set(type="BONE", keep_transform=True)
    print("RACKET ATTACHED TO BONE: RacketTilt")


# ---------------------------------------------------------------------------
# World-Space Anatomical Pose & 2-Bone Analytical IK Solver
# ---------------------------------------------------------------------------

def basis_from_y_and_z(y_axis, z_hint):
    y = y_axis.normalized()
    z_proj = z_hint - y * z_hint.dot(y)
    if z_proj.length < 1e-5:
        fallback = vec((1, 0, 0)) if abs(y.x) < 0.9 else vec((0, 0, 1))
        z_proj = fallback - y * fallback.dot(y)
    z = z_proj.normalized()
    x = y.cross(z).normalized()
    z = x.cross(y).normalized()
    m = mathutils.Matrix((
        (x.x, y.x, z.x, 0.0),
        (x.y, y.y, z.y, 0.0),
        (x.z, y.z, z.z, 0.0),
        (0.0, 0.0, 0.0, 1.0),
    ))
    return m


def set_pose_bone_world_basis(arm_obj, pb, target_rot_3x3):
    bpy.context.view_layer.update()
    rest_local = pb.bone.matrix_local.to_3x3()
    if pb.parent is not None:
        parent_pose = pb.parent.matrix.to_3x3()
        parent_rest = pb.parent.bone.matrix_local.to_3x3()
        rest_world_now = parent_pose @ parent_rest.inverted() @ rest_local
    else:
        rest_world_now = rest_local
    delta = rest_world_now.inverted() @ target_rot_3x3
    pb.rotation_mode = "QUATERNION"
    pb.rotation_quaternion = delta.to_quaternion()
    bpy.context.view_layer.update()


def aim_bone_world(arm_obj, bone_name, target_y_dir, target_z_hint):
    pb = arm_obj.pose.bones[bone_name]
    rot = basis_from_y_and_z(target_y_dir, target_z_hint).to_3x3()
    set_pose_bone_world_basis(arm_obj, pb, rot)


def solve_two_bone_ik(arm_obj, upper_name, lower_name, target_pos, pole_pos, lower_z_override=None):
    bpy.context.view_layer.update()
    upper_pb = arm_obj.pose.bones[upper_name]
    lower_pb = arm_obj.pose.bones[lower_name]

    root = upper_pb.head.copy()
    l1 = upper_pb.bone.length
    l2 = lower_pb.bone.length

    to_target = target_pos - root
    dist = to_target.length
    min_d = abs(l1 - l2) + 0.015
    max_d = (l1 + l2) - 0.008
    d = max(min_d, min(max_d, dist))
    dir_t = to_target.normalized() if dist > 1e-5 else vec((0, -1, 0))

    # Plane normal determined by pole point
    to_pole = pole_pos - root
    bend_dir = to_pole - dir_t * to_pole.dot(dir_t)
    if bend_dir.length < 1e-5:
        bend_dir = vec((0, -1, 0)) - dir_t * vec((0, -1, 0)).dot(dir_t)
    bend_dir.normalize()

    cos_a = max(-1.0, min(1.0, (l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d)))
    sin_a = math.sqrt(max(0.0, 1.0 - cos_a * cos_a))
    mid = root + dir_t * (l1 * cos_a) + bend_dir * (l1 * sin_a)
    end = root + dir_t * d

    upper_dir = (mid - root).normalized()
    lower_dir = (end - mid).normalized()

    aim_bone_world(arm_obj, upper_name, upper_dir, bend_dir)
    aim_bone_world(arm_obj, lower_name, lower_dir, lower_z_override if lower_z_override is not None else bend_dir)


def reset_pose(arm_obj):
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
        pb.scale = (1.0, 1.0, 1.0)
    bpy.context.view_layer.update()


def apply_athletic_pose(arm_obj, cfg):
    """
    Build a biomechanically grounded pose from world-space targets (Blender Z-up, facing -Y, Right = -X):
      hips_offset: (dx, dy, dz) offset of Hips from rest (0, 0.005, 0.943)
      hips_rot: (pitch_fwd_deg, yaw_right_deg, roll_right_deg)
      torso_rot: (pitch_fwd_deg, yaw_right_deg, roll_right_deg) split across Spine & Chest
      head_look: world direction head faces (default straight ahead toward opponent -Y)
      foot_r, foot_l: world ankle positions (default planted around z=0.115 so soles touch floor!)
      knee_r_pole, knee_l_pole: world knee forward/outward hints
      hand_r_pos, elbow_r_pole: right racket-hand wrist target & elbow pole
      hand_l_pos, elbow_l_pole: left balance-hand wrist target & elbow pole
      racket_tip_dir: desired world direction of blade tip (handle -> tip)
      racket_red_normal: desired world normal of RED forehand rubber face!
      racket_tilt_local_deg: (rx, ry, rz) baked onto RacketTilt child bone so spin tilt lives on RacketTilt!
      finger_curl_r: radians curling right fingers inward around handle
      thumb_curl_r: radians curling right thumb across forehand rubber edge
    """
    reset_pose(arm_obj)
    hips_pb = arm_obj.pose.bones["Hips"]

    # Hips translation in Hips bone local space (since Hips has roll_axis=(0,-1,0), local +Y=world +Z, local +Z=world -Y, local +X=world -X!)
    dx, dy, dz = cfg.get("hips_offset", (0.0, 0.0, -0.10))
    rest_m3 = hips_pb.bone.matrix_local.to_3x3()
    hips_pb.location = rest_m3.inverted() @ vec((dx, dy, dz))

    def rot_from_pyr(pitch_fwd_deg, yaw_right_deg, roll_right_deg):
        # World-space torso orientation:
        #   Rest torso has up = +Z, front = -Y, right = -X.
        #   pitch_fwd > 0 leans chest forward (-Y) -> rotation around +X by -pitch_fwd!
        #     Check: R_x(-a) applied to (0,0,1) = (0, sin(-a)*(-1)? Wait: R_x(a) maps (0,0,1) -> (0, -sin(a), cos(a))!
        #     So POSITIVE R_x(+a) tilts +Z toward -Y (FORWARD)!
        #   yaw_right > 0 turns torso toward right (-X) -> R_z(-yaw_right) maps (0,-1,0) -> (-sin(yaw), -cos(yaw), 0)!
        #   roll_right > 0 leans torso toward right (-X) -> R_y(-roll_right) maps (0,0,1) -> (-sin(roll), 0, cos(roll))!
        r = (
            mathutils.Matrix.Rotation(d2r(-yaw_right_deg), 3, "Z")
            @ mathutils.Matrix.Rotation(d2r(-roll_right_deg), 3, "Y")
            @ mathutils.Matrix.Rotation(d2r(pitch_fwd_deg), 3, "X")
        )
        return r

    hp, hy, hr = cfg.get("hips_rot", (10.0, 8.0, 0.0))
    r_hips = rot_from_pyr(hp, hy, hr)
    aim_bone_world(arm_obj, "Hips", r_hips @ vec((0, 0, 1)), r_hips @ vec((0, -1, 0)))

    tp, ty, tr = cfg.get("torso_rot", (20.0, 10.0, 0.0))
    r_spine = rot_from_pyr(hp + tp * 0.45, hy + ty * 0.45, hr + tr * 0.45)
    r_chest = rot_from_pyr(hp + tp, hy + ty, hr + tr)
    aim_bone_world(arm_obj, "Spine", r_spine @ vec((0, 0, 1)), r_spine @ vec((0, -1, 0)))
    aim_bone_world(arm_obj, "Chest", r_chest @ vec((0, 0, 1)), r_chest @ vec((0, -1, 0)))

    # Keep head upright and eyes locked forward toward the ball/opponent (-Y)!
    head_dir = vec(cfg.get("head_look", (0.0, -1.0, -0.10))).normalized()
    head_up = vec(cfg.get("head_up", (0.0, 0.0, 1.0))).normalized()
    neck_up = (r_chest @ vec((0, 0, 1))).lerp(head_up, 0.55).normalized()
    aim_bone_world(arm_obj, "Neck", neck_up, head_dir)
    aim_bone_world(arm_obj, "Head", head_up, head_dir)

    # Legs via analytical 2-bone IK keeping feet grounded flat on Z=0!
    foot_r = vec(cfg.get("foot_r", (-0.24, 0.10, 0.115)))
    foot_l = vec(cfg.get("foot_l", (0.24, -0.06, 0.115)))
    knee_r_pole = vec(cfg.get("knee_r_pole", (-0.34, -0.55, 0.48)))
    knee_l_pole = vec(cfg.get("knee_l_pole", (0.34, -0.60, 0.48)))
    solve_two_bone_ik(arm_obj, "Thigh.R", "Shin.R", foot_r, knee_r_pole)
    solve_two_bone_ik(arm_obj, "Thigh.L", "Shin.L", foot_l, knee_l_pole)

    # Keep feet flat on the floor (or angled slightly during dive)
    foot_r_fwd = vec(cfg.get("foot_r_fwd", (-0.28, -0.96, 0.0))).normalized()
    foot_l_fwd = vec(cfg.get("foot_l_fwd", (0.22, -0.97, 0.0))).normalized()
    foot_r_up = vec(cfg.get("foot_r_up", (0.0, 0.0, 1.0))).normalized()
    foot_l_up = vec(cfg.get("foot_l_up", (0.0, 0.0, 1.0))).normalized()
    aim_bone_world(arm_obj, "Foot.R", (foot_r_fwd + vec((0, 0, -0.45))).normalized(), foot_r_up)
    aim_bone_world(arm_obj, "Toe.R", foot_r_fwd, foot_r_up)
    aim_bone_world(arm_obj, "Foot.L", (foot_l_fwd + vec((0, 0, -0.45))).normalized(), foot_l_up)
    aim_bone_world(arm_obj, "Toe.L", foot_l_fwd, foot_l_up)

    # Right racket arm: subtle clavicle follow before 2-bone IK eliminates deltoid pinch on wide/high reaches.
    hand_r = vec(cfg.get("hand_r", (-0.24, -0.38, 0.94)))
    elbow_r_pole = vec(cfg.get("elbow_r_pole", (-0.52, 0.10, 0.86)))
    racket_tip_dir = vec(cfg.get("racket_tip_dir", (0.55, -0.82, 0.16))).normalized()
    racket_red_normal = vec(cfg.get("racket_red_normal", (0.12, -0.96, -0.10))).normalized()

    clav_r = arm_obj.pose.bones["Clavicle.R"]
    clav_r_rest_dir = (clav_r.tail - clav_r.head).normalized()
    clav_r_reach = (hand_r - clav_r.head).normalized()
    aim_bone_world(arm_obj, "Clavicle.R", clav_r_rest_dir.lerp(clav_r_reach, 0.18).normalized(), r_chest @ vec((0, -1, 0)))

    solve_two_bone_ik(arm_obj, "UpperArm.R", "Forearm.R", hand_r, elbow_r_pole)

    forearm_r = arm_obj.pose.bones["Forearm.R"]
    forearm_dir = (forearm_r.tail - forearm_r.head).normalized()
    hand_y = (forearm_dir * 0.60 + racket_tip_dir * 0.40).normalized()
    aim_bone_world(arm_obj, "Hand.R", hand_y, racket_red_normal)

    # Authentic shakehand grip: middle/ring/pinky curl tightly around handle, index rests along blade back, thumb presses blade front.
    pb_fingers_r = arm_obj.pose.bones["Fingers.R"]
    pb_fingers_r.rotation_mode = "XYZ"
    pb_fingers_r.rotation_euler = mathutils.Euler((d2r(cfg.get("finger_curl_r", 96.0)), 0.0, d2r(-12.0)), "XYZ")

    pb_index_r = arm_obj.pose.bones["IndexFinger.R"]
    pb_index_r.rotation_mode = "XYZ"
    pb_index_r.rotation_euler = mathutils.Euler((d2r(-8.0), d2r(6.0), d2r(22.0)), "XYZ")

    pb_thumb_r = arm_obj.pose.bones["Thumb.R"]
    pb_thumb_r.rotation_mode = "XYZ"
    pb_thumb_r.rotation_euler = mathutils.Euler((d2r(cfg.get("thumb_curl_r", 46.0)), d2r(-10.0), d2r(-24.0)), "XYZ")

    base_normal = vec(cfg.get("base_red_normal", racket_red_normal)).normalized()
    aim_bone_world(arm_obj, "RacketGrip", racket_tip_dir, base_normal)

    tilt_pb = arm_obj.pose.bones["RacketTilt"]
    tx, ty, tz = cfg.get("racket_tilt_deg", (0.0, 0.0, 0.0))
    tilt_pb.rotation_mode = "XYZ"
    tilt_pb.rotation_euler = mathutils.Euler((d2r(tx), d2r(ty), d2r(tz)), "XYZ")

    # Left balance arm: subtle clavicle follow + 2-bone IK.
    hand_l = vec(cfg.get("hand_l", (0.28, -0.34, 0.98)))
    elbow_l_pole = vec(cfg.get("elbow_l_pole", (0.50, 0.08, 0.92)))
    clav_l = arm_obj.pose.bones["Clavicle.L"]
    clav_l_rest_dir = (clav_l.tail - clav_l.head).normalized()
    clav_l_reach = (hand_l - clav_l.head).normalized()
    aim_bone_world(arm_obj, "Clavicle.L", clav_l_rest_dir.lerp(clav_l_reach, 0.16).normalized(), r_chest @ vec((0, -1, 0)))
    solve_two_bone_ik(arm_obj, "UpperArm.L", "Forearm.L", hand_l, elbow_l_pole)

    forearm_l = arm_obj.pose.bones["Forearm.L"]
    hand_l_dir = vec(cfg.get("hand_l_dir", (forearm_l.tail - forearm_l.head).normalized())).normalized()
    hand_l_palm = vec(cfg.get("hand_l_palm", (-0.6, -0.4, 0.6))).normalized()
    aim_bone_world(arm_obj, "Hand.L", hand_l_dir, hand_l_palm)

    pb_fingers_l = arm_obj.pose.bones["Fingers.L"]
    pb_fingers_l.rotation_mode = "XYZ"
    pb_fingers_l.rotation_euler = mathutils.Euler((d2r(cfg.get("finger_curl_l", 22.0)), 0.0, 0.0), "XYZ")
    pb_thumb_l = arm_obj.pose.bones["Thumb.L"]
    pb_thumb_l.rotation_mode = "XYZ"
    pb_thumb_l.rotation_euler = mathutils.Euler((d2r(10.0), 0.0, 0.0), "XYZ")

    bpy.context.view_layer.update()


# ---------------------------------------------------------------------------
# Complete Table Tennis Action Library (23 Actions)
# ---------------------------------------------------------------------------
# RacketTilt local axes (when blade extends forward-left horizontally from right hand):
#   +Y = handle -> blade tip
#   +Z = RED forehand face normal (facing opponent -Y)
#   +X = blade width (roughly +Z up / -Z down)
# Check rotation around +Y (handle roll):
#   R_y(+a) applied to +Z = (+sin(a), 0, cos(a)) -> moves RED normal toward +X!
#   When blade extends from right (-X) to left (+X) horizontally:
#     y_axis ≈ (+0.6, -0.8, 0), z_axis ≈ (0, -1, 0) -> x_axis = y x z ≈ (0, 0, -1) (DOWNWARD)!
#   WAIT: check cross product carefully!
#     y = (+0.7, -0.7, 0), z = (0, -1, 0) -> y x z = (0, 0, -0.7) -> +X points DOWN (-Z)!
#     So R_y(+angle) moves +Z (RED face normal) toward +X (DOWNWARD) = CLOSING THE BLADE FOR TOPSPIN!!
#     And R_y(-angle) moves +Z (RED face normal) toward -X (UPWARD) = OPENING THE BLADE FOR BACKSPIN / CHOP!!
#     And R_x(+angle) pitches the blade tip/face laterally (LEFT/RIGHT SIDESPIN)!!
#   We will verify EVERY SINGLE SIGN visually in Blender EEVEE renders right after running!

READY = {
    "hips_offset": (0.0, 0.02, -0.10),
    "hips_rot": (12.0, 10.0, 0.0),
    "torso_rot": (18.0, 8.0, 0.0),
    "head_look": (0.0, -1.0, -0.12),
    "foot_r": (-0.25, 0.12, 0.115),
    "foot_l": (0.25, -0.06, 0.115),
    "knee_r_pole": (-0.36, -0.55, 0.48),
    "knee_l_pole": (0.36, -0.62, 0.48),
    "hand_r": (-0.22, -0.36, 0.94),
    "elbow_r_pole": (-0.48, 0.04, 0.88),
    "racket_tip_dir": (0.58, -0.80, 0.12),
    "base_red_normal": (0.05, -1.0, 0.0),
    "racket_tilt_deg": (0.0, 8.0, 0.0),
    "hand_l": (0.26, -0.36, 0.98),
    "elbow_l_pole": (0.48, 0.05, 0.92),
}


def merge_cfg(base, patch):
    out = dict(base)
    out.update(patch)
    return out


def build_action_specs():
    specs = []

    # 1. idle_ready
    specs.append(("idle_ready", 36, [
        (0, READY),
        (18, merge_cfg(READY, {
            "hips_offset": (0.0, 0.02, -0.13),
            "torso_rot": (21.0, 8.0, 0.0),
            "hand_r": (-0.22, -0.38, 0.91),
            "hand_l": (0.26, -0.37, 0.95),
        })),
        (36, READY),
    ]))

    # 2. aim_lock
    aim = merge_cfg(READY, {
        "hips_offset": (0.0, -0.02, -0.16),
        "hips_rot": (16.0, 14.0, 0.0),
        "torso_rot": (24.0, 12.0, 0.0),
        "foot_r": (-0.28, 0.14, 0.115),
        "foot_l": (0.28, -0.08, 0.115),
        "hand_r": (-0.28, -0.34, 0.88),
        "racket_tip_dir": (0.50, -0.85, 0.10),
        "racket_tilt_deg": (0.0, 12.0, 0.0),
    })
    specs.append(("aim_lock", 24, [
        (0, aim),
        (12, merge_cfg(aim, {"hips_offset": (0.0, -0.02, -0.175)})),
        (24, aim),
    ]))

    # 3. focus_ready
    focus = merge_cfg(READY, {
        "hips_offset": (0.0, -0.04, -0.20),
        "hips_rot": (18.0, 18.0, 0.0),
        "torso_rot": (28.0, 16.0, 0.0),
        "foot_r": (-0.31, 0.16, 0.115),
        "foot_l": (0.31, -0.10, 0.115),
        "hand_r": (-0.26, -0.40, 0.86),
        "racket_tip_dir": (0.55, -0.82, 0.14),
        "racket_tilt_deg": (0.0, 14.0, 0.0),
        "hand_l": (0.22, -0.42, 0.90),
    })
    specs.append(("focus_ready", 30, [
        (0, focus),
        (15, merge_cfg(focus, {"hips_offset": (0.0, -0.04, -0.22), "hand_r": (-0.26, -0.41, 0.84)})),
        (30, focus),
    ]))

    # 4-7. Four-way athletic footwork loops
    specs.append(("walk_forward", 20, [
        (0, READY),
        (5, merge_cfg(READY, {"hips_offset": (0.0, -0.04, -0.08), "foot_r": (-0.24, -0.04, 0.18), "foot_l": (0.24, 0.08, 0.115)})),
        (10, merge_cfg(READY, {"hips_offset": (0.0, 0.0, -0.12)})),
        (15, merge_cfg(READY, {"hips_offset": (0.0, -0.04, -0.08), "foot_l": (0.24, -0.16, 0.18), "foot_r": (-0.24, 0.16, 0.115)})),
        (20, READY),
    ]))
    specs.append(("walk_back", 20, [
        (0, READY),
        (5, merge_cfg(READY, {"hips_offset": (0.0, 0.06, -0.08), "foot_r": (-0.24, 0.24, 0.18), "foot_l": (0.24, -0.08, 0.115)})),
        (10, merge_cfg(READY, {"hips_offset": (0.0, 0.02, -0.12)})),
        (15, merge_cfg(READY, {"hips_offset": (0.0, 0.06, -0.08), "foot_l": (0.24, 0.12, 0.18), "foot_r": (-0.24, 0.08, 0.115)})),
        (20, READY),
    ]))
    specs.append(("walk_left", 18, [
        (0, READY),
        (6, merge_cfg(READY, {"hips_offset": (0.08, 0.02, -0.08), "hips_rot": (12.0, 4.0, -6.0), "foot_l": (0.38, -0.06, 0.17), "foot_r": (-0.16, 0.12, 0.115)})),
        (12, merge_cfg(READY, {"hips_offset": (0.02, 0.02, -0.13), "foot_l": (0.30, -0.06, 0.115), "foot_r": (-0.20, 0.12, 0.115)})),
        (18, READY),
    ]))
    specs.append(("walk_right", 18, [
        (0, READY),
        (6, merge_cfg(READY, {"hips_offset": (-0.08, 0.02, -0.08), "hips_rot": (12.0, 14.0, 6.0), "foot_r": (-0.38, 0.12, 0.17), "foot_l": (0.16, -0.06, 0.115)})),
        (12, merge_cfg(READY, {"hips_offset": (-0.02, 0.02, -0.13), "foot_r": (-0.30, 0.12, 0.115), "foot_l": (0.20, -0.06, 0.115)})),
        (18, READY),
    ]))

    # 8-9. Explosive Sidesteps (tilting body & Strike Zone toward Sweet Spot)
    specs.append(("sidestep_right", 18, [
        (0, READY),
        (5, merge_cfg(READY, {
            "hips_offset": (-0.12, 0.04, -0.16),
            "hips_rot": (14.0, 26.0, 12.0), "torso_rot": (20.0, 20.0, 10.0),
            "foot_r": (-0.42, 0.16, 0.12), "foot_l": (0.12, -0.08, 0.14),
            "hand_r": (-0.46, -0.26, 0.88), "elbow_r_pole": (-0.64, 0.12, 0.84),
            "racket_tip_dir": (0.25, -0.95, 0.12),
        })),
        (11, merge_cfg(READY, {
            "hips_offset": (-0.18, 0.02, -0.19),
            "hips_rot": (16.0, 32.0, 14.0), "torso_rot": (22.0, 24.0, 12.0),
            "foot_r": (-0.46, 0.14, 0.115), "foot_l": (0.08, -0.06, 0.115),
            "hand_r": (-0.54, -0.28, 0.86), "elbow_r_pole": (-0.70, 0.12, 0.82),
            "racket_tip_dir": (0.30, -0.94, 0.12),
        })),
        (18, READY),
    ]))
    specs.append(("sidestep_left", 18, [
        (0, READY),
        (5, merge_cfg(READY, {
            "hips_offset": (0.12, 0.0, -0.16),
            "hips_rot": (14.0, -14.0, -12.0), "torso_rot": (20.0, -12.0, -10.0),
            "foot_l": (0.42, -0.08, 0.12), "foot_r": (-0.12, 0.12, 0.14),
            "hand_r": (0.02, -0.44, 0.90), "elbow_r_pole": (-0.28, -0.10, 0.84),
            "racket_tip_dir": (0.85, -0.50, 0.10),
        })),
        (11, merge_cfg(READY, {
            "hips_offset": (0.18, -0.02, -0.19),
            "hips_rot": (16.0, -20.0, -14.0), "torso_rot": (22.0, -16.0, -12.0),
            "foot_l": (0.46, -0.10, 0.115), "foot_r": (-0.08, 0.10, 0.115),
            "hand_r": (0.08, -0.46, 0.88), "elbow_r_pole": (-0.24, -0.12, 0.82),
            "racket_tip_dir": (0.88, -0.45, 0.10),
        })),
        (18, READY),
    ]))

    # 10-11. Extreme Dives (grounded athletic lunge stretching fully wide)
    specs.append(("dive_right", 32, [
        (0, READY),
        (8, merge_cfg(READY, {
            "hips_offset": (-0.34, -0.04, -0.34),
            "hips_rot": (26.0, 28.0, 28.0), "torso_rot": (22.0, 18.0, 18.0),
            "foot_r": (-0.64, -0.12, 0.115), "foot_l": (0.18, 0.18, 0.125),
            "knee_r_pole": (-0.72, -0.55, 0.42), "knee_l_pole": (0.12, -0.45, 0.35),
            "hand_r": (-0.96, -0.46, 0.78), "elbow_r_pole": (-0.72, 0.08, 0.88),
            "racket_tip_dir": (-0.75, -0.60, 0.25), "base_red_normal": (0.15, -0.82, 0.55),
            "racket_tilt_deg": (0.0, -24.0, 0.0),
            "hand_l": (0.20, 0.12, 0.88), "elbow_l_pole": (0.40, 0.35, 0.92),
        })),
        (18, merge_cfg(READY, {
            "hips_offset": (-0.22, -0.02, -0.24),
            "hips_rot": (18.0, 18.0, 14.0), "torso_rot": (18.0, 12.0, 10.0),
            "foot_r": (-0.50, -0.02, 0.115), "foot_l": (0.20, 0.06, 0.115),
            "hand_r": (-0.64, -0.38, 0.86), "racket_tip_dir": (0.10, -0.96, 0.20),
        })),
        (32, READY),
    ]))

    specs.append(("dive_left", 32, [
        (0, READY),
        (8, merge_cfg(READY, {
            "hips_offset": (0.34, -0.04, -0.34),
            "hips_rot": (26.0, -34.0, -28.0), "torso_rot": (22.0, -24.0, -18.0),
            "foot_l": (0.64, -0.12, 0.115), "foot_r": (-0.18, 0.18, 0.125),
            "knee_l_pole": (0.72, -0.55, 0.42), "knee_r_pole": (-0.12, -0.45, 0.35),
            "hand_r": (0.48, -0.58, 0.80), "elbow_r_pole": (0.10, -0.12, 0.86),
            "racket_tip_dir": (0.85, -0.45, 0.20), "base_red_normal": (-0.20, 0.72, -0.66),
            "racket_tilt_deg": (0.0, 22.0, 0.0),
            "hand_l": (0.62, 0.16, 0.84), "elbow_l_pole": (0.58, 0.40, 0.92),
        })),
        (18, merge_cfg(READY, {
            "hips_offset": (0.20, -0.02, -0.22),
            "hips_rot": (18.0, -18.0, -14.0), "torso_rot": (18.0, -12.0, -10.0),
            "foot_l": (0.48, -0.06, 0.115), "foot_r": (-0.20, 0.10, 0.115),
            "hand_r": (0.16, -0.44, 0.88),
        })),
        (32, READY),
    ]))

    # 12. fh_drive_topspin: deep low-back coil -> explosive low-to-high forward brush with CLOSED blade (~40 deg forward)!
    specs.append(("fh_drive_topspin", 26, [
        (0, READY),
        (7, merge_cfg(READY, {
            "hips_offset": (-0.06, 0.06, -0.17),
            "hips_rot": (16.0, 38.0, 6.0), "torso_rot": (22.0, 34.0, 6.0),
            "foot_r": (-0.28, 0.18, 0.115), "foot_l": (0.24, -0.08, 0.115),
            "hand_r": (-0.54, 0.12, 0.74), "elbow_r_pole": (-0.56, 0.30, 0.96),
            "racket_tip_dir": (-0.30, -0.82, -0.48),
            "base_red_normal": (0.30, -0.94, 0.0),
            "racket_tilt_deg": (0.0, 38.0, 0.0),
            "hand_l": (0.08, -0.42, 0.98),
        })),
        (13, merge_cfg(READY, {
            "hips_offset": (0.03, -0.04, -0.07),
            "hips_rot": (10.0, -8.0, -2.0), "torso_rot": (14.0, -14.0, -2.0),
            "foot_r": (-0.26, 0.14, 0.115), "foot_l": (0.24, -0.08, 0.115),
            "hand_r": (-0.24, -0.48, 0.98), "elbow_r_pole": (-0.48, -0.08, 0.84),
            "racket_tip_dir": (0.68, -0.70, 0.20),
            "base_red_normal": (0.05, -0.98, 0.0),
            "racket_tilt_deg": (0.0, 44.0, 0.0),
            "hand_l": (0.34, -0.14, 0.96),
        })),
        (19, merge_cfg(READY, {
            "hips_offset": (0.05, -0.06, -0.04),
            "hips_rot": (6.0, -28.0, -4.0), "torso_rot": (8.0, -26.0, -4.0),
            "hand_r": (0.08, -0.42, 1.38), "elbow_r_pole": (-0.32, -0.25, 1.05),
            "racket_tip_dir": (0.76, -0.42, 0.48),
            "base_red_normal": (0.0, -0.96, 0.0),
            "racket_tilt_deg": (0.0, 38.0, 0.0),
            "hand_l": (0.36, 0.04, 0.92),
        })),
        (26, READY),
    ]))

    # 13. bh_drive_topspin: compact coil in front of waist, snappy forward-up backhand loop (BLACK face closed forward!)
    specs.append(("bh_drive_topspin", 24, [
        (0, READY),
        (6, merge_cfg(READY, {
            "hips_offset": (0.03, 0.02, -0.16),
            "hips_rot": (16.0, -12.0, -4.0), "torso_rot": (22.0, -14.0, -4.0),
            "hand_r": (0.12, -0.34, 0.84), "elbow_r_pole": (-0.32, -0.26, 0.88),
            "racket_tip_dir": (0.86, -0.25, -0.42),
            "base_red_normal": (0.0, 1.0, 0.0),
            "racket_tilt_deg": (0.0, -38.0, 0.0),
        })),
        (12, merge_cfg(READY, {
            "hips_offset": (-0.02, -0.04, -0.08),
            "hips_rot": (10.0, 10.0, 2.0), "torso_rot": (14.0, 12.0, 2.0),
            "hand_r": (-0.10, -0.52, 1.06), "elbow_r_pole": (-0.40, -0.28, 0.90),
            "racket_tip_dir": (0.58, -0.72, 0.36),
            "base_red_normal": (0.0, 1.0, 0.0),
            "racket_tilt_deg": (0.0, -42.0, 0.0),
        })),
        (17, merge_cfg(READY, {
            "hips_offset": (-0.04, -0.04, -0.06),
            "hand_r": (-0.30, -0.48, 1.24), "elbow_r_pole": (-0.50, -0.15, 0.96),
            "racket_tip_dir": (-0.15, -0.82, 0.55),
            "base_red_normal": (0.0, 1.0, 0.0),
            "racket_tilt_deg": (0.0, -34.0, 0.0),
        })),
        (24, READY),
    ]))

    # 14. fh_sidespin_right: hook loop curving right (+X) — RED face clearly yawed right-forward via RacketTilt.x
    specs.append(("fh_sidespin_right", 26, [
        (0, READY),
        (7, merge_cfg(READY, {
            "hips_offset": (-0.07, 0.04, -0.15),
            "hips_rot": (14.0, 32.0, 6.0), "torso_rot": (20.0, 28.0, 6.0),
            "hand_r": (-0.52, -0.08, 0.86), "elbow_r_pole": (-0.58, 0.22, 0.92),
            "racket_tip_dir": (0.25, -0.92, 0.28),
            "base_red_normal": (0.05, -0.99, 0.0),
            "racket_tilt_deg": (-26.0, 20.0, 0.0),
        })),
        (13, merge_cfg(READY, {
            "hips_offset": (0.03, -0.04, -0.08),
            "hips_rot": (10.0, -12.0, -4.0), "torso_rot": (14.0, -18.0, -4.0),
            "hand_r": (-0.18, -0.48, 0.98), "elbow_r_pole": (-0.46, -0.10, 0.86),
            "racket_tip_dir": (0.48, -0.78, 0.40),
            "base_red_normal": (0.05, -0.99, 0.0),
            "racket_tilt_deg": (-34.0, 22.0, 0.0),
        })),
        (19, merge_cfg(READY, {
            "hips_offset": (0.05, -0.05, -0.06),
            "hips_rot": (8.0, -26.0, -6.0), "torso_rot": (10.0, -24.0, -6.0),
            "hand_r": (0.16, -0.44, 1.16), "elbow_r_pole": (-0.26, -0.24, 0.96),
            "racket_tip_dir": (0.76, -0.44, 0.48),
            "base_red_normal": (0.05, -0.99, 0.0),
            "racket_tilt_deg": (-24.0, 18.0, 0.0),
        })),
        (26, READY),
    ]))

    # 15. fh_sidespin_left: reverse inside-out fade curving left (-X) — RED face clearly yawed outward-right via RacketTilt.x
    specs.append(("fh_sidespin_left", 26, [
        (0, READY),
        (7, merge_cfg(READY, {
            "hips_offset": (-0.02, 0.03, -0.14),
            "hips_rot": (14.0, 18.0, 2.0), "torso_rot": (18.0, 16.0, 2.0),
            "hand_r": (-0.26, -0.20, 0.92), "elbow_r_pole": (-0.48, 0.14, 0.92),
            "racket_tip_dir": (0.62, -0.75, 0.22),
            "base_red_normal": (0.0, -1.0, 0.0),
            "racket_tilt_deg": (16.0, 14.0, -12.0),
        })),
        (13, merge_cfg(READY, {
            "hips_offset": (-0.05, -0.04, -0.08),
            "hips_rot": (10.0, -4.0, 6.0), "torso_rot": (14.0, -8.0, 6.0),
            "hand_r": (-0.34, -0.48, 1.00), "elbow_r_pole": (-0.56, -0.04, 0.88),
            "racket_tip_dir": (0.58, -0.76, 0.28),
            "base_red_normal": (0.0, -1.0, 0.0),
            "racket_tilt_deg": (20.0, 14.0, -16.0),
        })),
        (19, merge_cfg(READY, {
            "hips_offset": (-0.04, -0.04, -0.07),
            "hand_r": (-0.46, -0.42, 1.16), "elbow_r_pole": (-0.60, 0.04, 0.94),
            "racket_tip_dir": (0.30, -0.86, 0.40),
            "base_red_normal": (0.0, -1.0, 0.0),
            "racket_tilt_deg": (14.0, 12.0, -12.0),
        })),
        (26, READY),
    ]))

    # 16. fh_flat_hit: crisp direct punch with upright vertical blade
    specs.append(("fh_flat_hit", 22, [
        (0, READY),
        (6, merge_cfg(READY, {
            "hips_offset": (-0.04, 0.04, -0.11),
            "hips_rot": (12.0, 26.0, 4.0), "torso_rot": (16.0, 22.0, 4.0),
            "hand_r": (-0.46, -0.10, 0.96), "elbow_r_pole": (-0.56, 0.22, 0.96),
            "racket_tip_dir": (0.25, -0.96, 0.05),
            "base_red_normal": (0.10, -0.99, 0.0),
            "racket_tilt_deg": (0.0, 4.0, 0.0),
        })),
        (11, merge_cfg(READY, {
            "hips_offset": (0.02, -0.06, -0.08),
            "hips_rot": (10.0, -8.0, -2.0), "torso_rot": (12.0, -12.0, -2.0),
            "hand_r": (-0.22, -0.54, 1.00), "elbow_r_pole": (-0.48, -0.10, 0.92),
            "racket_tip_dir": (0.62, -0.78, 0.06),
            "base_red_normal": (0.05, -0.99, 0.0),
            "racket_tilt_deg": (0.0, 6.0, 0.0),
        })),
        (16, merge_cfg(READY, {
            "hips_offset": (0.03, -0.06, -0.08),
            "hand_r": (-0.02, -0.50, 1.08),
            "racket_tip_dir": (0.72, -0.68, 0.14),
            "racket_tilt_deg": (0.0, 6.0, 0.0),
        })),
        (22, READY),
    ]))

    # 17. fh_smash: high overhead windup -> explosive downward-forward smash
    specs.append(("fh_smash", 24, [
        (0, READY),
        (6, merge_cfg(READY, {
            "hips_offset": (-0.06, 0.06, -0.04),
            "hips_rot": (4.0, 42.0, 6.0), "torso_rot": (4.0, 36.0, 6.0),
            "head_look": (0.0, -0.92, 0.38),
            "hand_r": (-0.48, 0.04, 1.48), "elbow_r_pole": (-0.64, 0.20, 1.24),
            "racket_tip_dir": (-0.15, -0.45, 0.88),
            "base_red_normal": (0.25, -0.94, 0.0),
            "racket_tilt_deg": (0.0, 18.0, 0.0),
            "hand_l": (0.14, -0.48, 1.32),
        })),
        (11, merge_cfg(READY, {
            "hips_offset": (0.04, -0.10, -0.10),
            "hips_rot": (16.0, -14.0, -4.0), "torso_rot": (22.0, -20.0, -4.0),
            "hand_r": (-0.22, -0.56, 1.22), "elbow_r_pole": (-0.52, -0.15, 1.12),
            "racket_tip_dir": (0.55, -0.78, 0.28),
            "base_red_normal": (0.05, -0.98, 0.0),
            "racket_tilt_deg": (0.0, 26.0, 0.0),
            "hand_l": (0.38, 0.02, 0.90),
        })),
        (17, merge_cfg(READY, {
            "hips_offset": (0.06, -0.10, -0.15),
            "hips_rot": (20.0, -32.0, -6.0), "torso_rot": (24.0, -28.0, -6.0),
            "hand_r": (0.18, -0.42, 0.90), "elbow_r_pole": (-0.24, -0.22, 0.86),
            "racket_tip_dir": (0.82, -0.50, -0.25),
            "racket_tilt_deg": (0.0, 22.0, 0.0),
        })),
        (24, READY),
    ]))

    # 18. fh_chop_backspin: high shoulder windup -> smooth downward-forward slice with WIDE OPEN blade (~48 deg skyward)!
    specs.append(("fh_chop_backspin", 28, [
        (0, READY),
        (8, merge_cfg(READY, {
            "hips_offset": (-0.05, 0.06, -0.07),
            "hips_rot": (8.0, 36.0, 4.0), "torso_rot": (12.0, 30.0, 4.0),
            "hand_r": (-0.48, 0.04, 1.28), "elbow_r_pole": (-0.60, 0.22, 1.06),
            "racket_tip_dir": (0.20, -0.82, 0.54),
            "base_red_normal": (0.15, -0.98, 0.0),
            "racket_tilt_deg": (0.0, -46.0, 0.0),
        })),
        (15, merge_cfg(READY, {
            "hips_offset": (0.02, -0.04, -0.18),
            "hips_rot": (18.0, 2.0, 0.0), "torso_rot": (24.0, -4.0, 0.0),
            "hand_r": (-0.22, -0.50, 0.86), "elbow_r_pole": (-0.48, -0.06, 0.86),
            "racket_tip_dir": (0.64, -0.76, -0.08),
            "base_red_normal": (0.05, -0.99, 0.0),
            "racket_tilt_deg": (0.0, -52.0, 0.0),
        })),
        (21, merge_cfg(READY, {
            "hips_offset": (0.04, -0.05, -0.20),
            "hips_rot": (20.0, -14.0, -2.0), "torso_rot": (24.0, -16.0, -2.0),
            "hand_r": (0.06, -0.44, 0.72), "elbow_r_pole": (-0.30, -0.14, 0.80),
            "racket_tip_dir": (0.76, -0.60, -0.24),
            "base_red_normal": (0.0, -0.99, 0.0),
            "racket_tilt_deg": (0.0, -48.0, 0.0),
        })),
        (28, READY),
    ]))

    # 19. bh_chop_backspin: raised near left chest -> steep downward backhand slice with open BLACK blade!
    specs.append(("bh_chop_backspin", 28, [
        (0, READY),
        (8, merge_cfg(READY, {
            "hips_offset": (0.04, 0.04, -0.08),
            "hips_rot": (10.0, -22.0, -4.0), "torso_rot": (14.0, -22.0, -4.0),
            "hand_r": (0.14, -0.26, 1.24), "elbow_r_pole": (-0.24, -0.26, 1.04),
            "racket_tip_dir": (0.66, -0.55, 0.50),
            "base_red_normal": (0.0, 1.0, 0.0),
            "racket_tilt_deg": (0.0, 46.0, 0.0),
        })),
        (15, merge_cfg(READY, {
            "hips_offset": (-0.02, -0.04, -0.18),
            "hips_rot": (18.0, 8.0, 2.0), "torso_rot": (22.0, 10.0, 2.0),
            "hand_r": (-0.14, -0.52, 0.84), "elbow_r_pole": (-0.42, -0.20, 0.86),
            "racket_tip_dir": (0.64, -0.76, -0.10),
            "base_red_normal": (0.0, 1.0, 0.0),
            "racket_tilt_deg": (0.0, 50.0, 0.0),
        })),
        (21, merge_cfg(READY, {
            "hips_offset": (-0.04, -0.04, -0.20),
            "hand_r": (-0.36, -0.44, 0.72), "elbow_r_pole": (-0.54, -0.08, 0.82),
            "racket_tip_dir": (0.12, -0.92, -0.34),
            "base_red_normal": (0.0, 1.0, 0.0),
            "racket_tilt_deg": (0.0, 44.0, 0.0),
        })),
        (28, READY),
    ]))

    # 20. push_short: step right foot in, compact delicate open-blade touch near net
    specs.append(("push_short", 22, [
        (0, READY),
        (6, merge_cfg(READY, {
            "hips_offset": (-0.02, -0.08, -0.15),
            "hips_rot": (18.0, 8.0, 0.0), "torso_rot": (24.0, 6.0, 0.0),
            "foot_r": (-0.22, -0.10, 0.115), "foot_l": (0.24, 0.06, 0.115),
            "hand_r": (-0.18, -0.44, 0.88), "elbow_r_pole": (-0.44, -0.10, 0.86),
            "racket_tip_dir": (0.72, -0.68, 0.05),
            "base_red_normal": (0.0, -1.0, 0.0),
            "racket_tilt_deg": (0.0, -38.0, 0.0),
        })),
        (12, merge_cfg(READY, {
            "hips_offset": (-0.02, -0.11, -0.16),
            "hips_rot": (20.0, 4.0, 0.0), "torso_rot": (26.0, 4.0, 0.0),
            "foot_r": (-0.22, -0.14, 0.115), "foot_l": (0.24, 0.06, 0.115),
            "hand_r": (-0.16, -0.54, 0.85), "elbow_r_pole": (-0.44, -0.18, 0.84),
            "racket_tip_dir": (0.72, -0.68, 0.0),
            "base_red_normal": (0.0, -1.0, 0.0),
            "racket_tilt_deg": (0.0, -40.0, 0.0),
        })),
        (22, READY),
    ]))

    # 21. push_long: deep aggressive forward knife push with open backspin blade
    specs.append(("push_long", 24, [
        (0, READY),
        (6, merge_cfg(READY, {
            "hips_offset": (-0.03, -0.05, -0.15),
            "hips_rot": (18.0, 14.0, 0.0), "torso_rot": (24.0, 12.0, 0.0),
            "foot_r": (-0.24, -0.06, 0.115), "foot_l": (0.24, 0.06, 0.115),
            "hand_r": (-0.26, -0.34, 0.92), "elbow_r_pole": (-0.50, 0.02, 0.88),
            "racket_tip_dir": (0.64, -0.76, 0.06),
            "base_red_normal": (0.0, -1.0, 0.0),
            "racket_tilt_deg": (0.0, -44.0, 0.0),
        })),
        (13, merge_cfg(READY, {
            "hips_offset": (0.0, -0.16, -0.18),
            "hips_rot": (22.0, -6.0, 0.0), "torso_rot": (28.0, -6.0, 0.0),
            "foot_r": (-0.22, -0.20, 0.115), "foot_l": (0.24, 0.08, 0.115),
            "hand_r": (-0.12, -0.68, 0.82), "elbow_r_pole": (-0.44, -0.26, 0.82),
            "racket_tip_dir": (0.58, -0.80, -0.06),
            "base_red_normal": (0.0, -1.0, 0.0),
            "racket_tilt_deg": (0.0, -48.0, 0.0),
        })),
        (24, READY),
    ]))

    # 22. serve_toss_stroke: left-hand vertical ball toss + right-hand pendulum/under-cut stroke
    specs.append(("serve_toss_stroke", 36, [
        (0, merge_cfg(READY, {
            "hips_rot": (12.0, 40.0, 0.0), "torso_rot": (18.0, 26.0, 0.0),
            "hand_l": (0.02, -0.44, 0.90), "elbow_l_pole": (0.34, -0.12, 0.86),
            "hand_l_dir": (0.0, -1.0, 0.0), "hand_l_palm": (0.0, 0.0, 1.0), "finger_curl_l": 4.0,
            "hand_r": (-0.40, -0.16, 0.92), "elbow_r_pole": (-0.54, 0.18, 0.90),
            "racket_tip_dir": (0.45, -0.88, -0.12),
            "racket_tilt_deg": (16.0, -32.0, 0.0),
        })),
        (10, merge_cfg(READY, {
            "hips_offset": (0.0, 0.02, -0.05),
            "hips_rot": (8.0, 44.0, 0.0), "torso_rot": (10.0, 28.0, 0.0),
            "head_look": (0.0, -0.88, 0.45),
            "hand_l": (0.04, -0.48, 1.38), "elbow_l_pole": (0.34, -0.20, 1.05),
            "hand_l_dir": (0.0, -0.8, 0.6), "hand_l_palm": (0.0, 0.0, 1.0), "finger_curl_l": 2.0,
            "hand_r": (-0.52, 0.04, 1.08), "elbow_r_pole": (-0.62, 0.28, 0.98),
            "racket_tip_dir": (0.18, -0.92, 0.34),
            "racket_tilt_deg": (20.0, -36.0, 0.0),
        })),
        (20, merge_cfg(READY, {
            "hips_offset": (0.02, -0.04, -0.13),
            "hips_rot": (14.0, 10.0, 0.0), "torso_rot": (20.0, 4.0, 0.0),
            "hand_l": (0.28, -0.26, 0.96),
            "hand_r": (-0.18, -0.50, 0.88), "elbow_r_pole": (-0.46, -0.10, 0.86),
            "racket_tip_dir": (0.64, -0.74, -0.18),
            "racket_tilt_deg": (26.0, -34.0, 0.0),
        })),
        (28, merge_cfg(READY, {
            "hips_rot": (12.0, 0.0, 0.0), "torso_rot": (16.0, -4.0, 0.0),
            "hand_r": (0.02, -0.46, 1.04),
            "racket_tip_dir": (0.72, -0.66, 0.18),
            "racket_tilt_deg": (10.0, -10.0, 0.0),
        })),
        (36, READY),
    ]))

    # 23. off_balance_stumble: heavy Balance recoil / pop-up stagger
    specs.append(("off_balance_stumble", 26, [
        (0, READY),
        (8, merge_cfg(READY, {
            "hips_offset": (-0.10, 0.10, -0.14),
            "hips_rot": (-6.0, 16.0, 16.0), "torso_rot": (-10.0, 12.0, 14.0),
            "foot_r": (-0.34, 0.24, 0.115), "foot_l": (0.26, -0.14, 0.18),
            "hand_r": (-0.44, -0.26, 1.18), "elbow_r_pole": (-0.58, 0.14, 0.96),
            "racket_tip_dir": (0.20, -0.82, 0.54),
            "racket_tilt_deg": (0.0, -34.0, 0.0),
            "hand_l": (0.48, -0.14, 1.24), "elbow_l_pole": (0.52, 0.20, 1.02),
        })),
        (17, merge_cfg(READY, {
            "hips_offset": (-0.04, 0.04, -0.12),
            "hips_rot": (4.0, 10.0, 6.0), "torso_rot": (10.0, 8.0, 6.0),
            "hand_r": (-0.30, -0.34, 1.02),
        })),
        (26, READY),
    ]))

    return specs


def bake_all_actions(arm_obj):
    bpy.ops.object.select_all(action="DESELECT")
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="POSE")

    if arm_obj.animation_data is None:
        arm_obj.animation_data_create()

    specs = build_action_specs()
    created_actions = []

    for name, frame_end, keyframes in specs:
        action = bpy.data.actions.new(name=name)
        action.use_fake_user = True
        arm_obj.animation_data.action = action

        for frame, cfg in keyframes:
            bpy.context.scene.frame_set(frame)
            apply_athletic_pose(arm_obj, cfg)
            for pb in arm_obj.pose.bones:
                if pb.rotation_mode == "QUATERNION":
                    pb.keyframe_insert(data_path="rotation_quaternion", frame=frame)
                else:
                    pb.keyframe_insert(data_path="rotation_euler", frame=frame)
                if pb.name == "Hips":
                    pb.keyframe_insert(data_path="location", frame=frame)

        track = arm_obj.animation_data.nla_tracks.new()
        track.name = name
        strip = track.strips.new(name=name, start=0, action=action)
        strip.action_frame_start = 0
        strip.action_frame_end = frame_end
        track.mute = True
        created_actions.append(name)

    arm_obj.animation_data.action = bpy.data.actions["idle_ready"]
    bpy.context.scene.frame_set(0)
    bpy.ops.object.mode_set(mode="OBJECT")
    print(f"BAKED ACTIONS ({len(created_actions)}): {', '.join(created_actions)}")
    return created_actions


def export_assets(arm_obj):
    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)

    arm_obj.animation_data.action = None
    for track in arm_obj.animation_data.nla_tracks:
        track.mute = False

    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        export_yup=True,
        export_apply=False,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_skins=True,
        export_all_influences=False,
        export_def_bones=False,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_nla_strips=True,
        export_nla_strips_merged_animation_name="",
        export_bake_animation=True,
        export_sampling_interpolation_fallback="LINEAR",
        export_optimize_animation_size=True,
    )
    print(f"EXPORTED GLB: {OUT_GLB} ({os.path.getsize(OUT_GLB)} bytes)")


def render_verification_previews(arm_obj):
    if not PREVIEW_DIR:
        return
    os.makedirs(PREVIEW_DIR, exist_ok=True)

    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 768
    scene.render.resolution_y = 768
    world = bpy.data.worlds.new("PreviewWorld")
    world.color = (0.14, 0.16, 0.21)
    scene.world = world

    key_data = bpy.data.lights.new("KeyLight", type="SUN")
    key_data.energy = 3.2
    key = bpy.data.objects.new("KeyLight", key_data)
    key.rotation_euler = (d2r(50), d2r(15), d2r(35))
    scene.collection.objects.link(key)

    fill_data = bpy.data.lights.new("FillLight", type="AREA")
    fill_data.energy = 140.0
    fill_data.size = 3.0
    fill = bpy.data.objects.new("FillLight", fill_data)
    fill.location = (-2.2, -2.5, 2.0)
    fill.rotation_euler = (vec((0, 0, 1.0)) - fill.location).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(fill)

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 50.0
    cam = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam

    for track in arm_obj.animation_data.nla_tracks:
        track.mute = True

    shots = [
        ("01_idle_front", "idle_ready", 0, (-0.35, -2.75, 1.15), (0.0, 0.0, 0.90)),
        ("02_grip_closeup", "idle_ready", 0, None, None),
        ("03_fh_topspin_contact", "fh_drive_topspin", 13, (-1.65, -2.05, 1.18), (-0.10, -0.25, 0.95)),
        ("04_fh_chop_contact", "fh_chop_backspin", 15, (-1.65, -2.05, 1.18), (-0.10, -0.25, 0.88)),
        ("05_fh_sidespin_right", "fh_sidespin_right", 13, (-0.25, -2.65, 1.18), (-0.05, -0.25, 0.95)),
        ("06_fh_sidespin_left", "fh_sidespin_left", 13, (-0.25, -2.65, 1.18), (-0.15, -0.25, 0.95)),
        ("07_fh_smash_contact", "fh_smash", 11, (-1.75, -2.10, 1.32), (-0.05, -0.25, 1.08)),
        ("08_dive_right", "dive_right", 8, (-0.45, -3.05, 1.15), (-0.35, -0.15, 0.72)),
    ]

    for tag, act_name, frame, cam_loc, look_at in shots:
        arm_obj.animation_data.action = bpy.data.actions[act_name]
        scene.frame_set(frame)
        bpy.context.view_layer.update()

        if tag == "02_grip_closeup":
            pb = arm_obj.pose.bones["RacketTilt"]
            grip_world = arm_obj.matrix_world @ pb.head
            cam.location = grip_world + vec((-0.34, -0.44, 0.24))
            look_target = grip_world + vec((0.05, -0.06, 0.02))
        else:
            cam.location = vec(cam_loc)
            look_target = vec(look_at)

        cam.rotation_euler = (look_target - cam.location).to_track_quat("-Z", "Y").to_euler()
        out_png = os.path.join(PREVIEW_DIR, f"preview_{tag}.png")
        scene.render.filepath = out_png
        bpy.ops.render.render(write_still=True)
        print(f"PREVIEW SAVED: {out_png}")


def main():
    clear_scene()
    human = import_and_clean_human()
    racket = import_and_normalize_racket()
    arm_obj = build_armature()
    skin_human_to_armature(human, arm_obj)
    attach_racket_to_rig(racket, arm_obj)
    bake_all_actions(arm_obj)
    export_assets(arm_obj)
    render_verification_previews(arm_obj)


if __name__ == "__main__":
    main()
