import bmesh
import bpy
import glob
import json
import math
import mathutils
import os
import sys

REPO_ROOT = r"d:\TableTennisProject"
HUMAN_GLB = os.path.join(REPO_ROOT, "simple_male_humanoid_body_-_by_jeanx.glb")
RACKET_GLB = os.path.join(REPO_ROOT, "joola_rosskopf_table_tennis_racket_free.glb")
OUT_GLB = os.path.join(REPO_ROOT, "assets", "characters", "player_rigged.glb")
OUT_BLEND = os.path.join(REPO_ROOT, "tools", "blender", "player_rigged.blend")
DEFAULT_MOCAP_DIR = os.path.join(REPO_ROOT, "assets", "mocap_clips")

PREVIEW_DIR = None
MOCAP_DIR = DEFAULT_MOCAP_DIR
RENDER_ACTION = None
for i, arg in enumerate(sys.argv):
    if arg == "--preview-dir" and i + 1 < len(sys.argv):
        PREVIEW_DIR = sys.argv[i + 1]
    elif arg == "--mocap-dir" and i + 1 < len(sys.argv):
        MOCAP_DIR = sys.argv[i + 1]
    elif arg == "--render-action" and i + 1 < len(sys.argv):
        RENDER_ACTION = sys.argv[i + 1]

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

    bm = bmesh.new()
    bm.from_mesh(human.data)
    before_v = len(bm.verts)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.003)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(human.data)
    bm.free()
    human.data.update()
    print(f"WELDED HUMAN SEAMS: {before_v} -> {len(human.data.vertices)} verts")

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
                bsdf.inputs["Roughness"].default_value = 0.56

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

    # Origin sits in the middle of the flared handle (~22% up from handle butt, right in the shakehand palm crease).
    cx = 0.5 * (min(xs) + max(xs))
    cy = 0.5 * (min(ys) + max(ys))
    grip_z = min(zs) + raw_height * 0.22

    for v in racket.data.vertices:
        v.co.x = (v.co.x - cx) * scale_factor
        v.co.y = (v.co.y - cy) * scale_factor
        v.co.z = (v.co.z - grip_z) * scale_factor
    racket.data.update()

    # Map normalized racket (+Z = blade tip, -Y = RED forehand face, +X = blade width)
    # onto RacketTilt bone local space (+Y = blade tip, +Z = RED forehand face, +X = blade width).
    rot_m = mathutils.Matrix.Rotation(d2r(-90.0), 4, "X")
    for v in racket.data.vertices:
        v.co = rot_m @ v.co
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

    # Bilateral arms with split UpperArmTwist and ForearmTwist bones so pronation/supination twists smoothly without sleeve pinching.
    for side, sx in [("R", -1.0), ("L", 1.0)]:
        sh = vec((sx * 0.185, 0.048, 1.430 + z_off))
        el = vec((sx * 0.312, 0.018, 1.190 + z_off))
        wr = vec((sx * 0.405, -0.058, 0.990 + z_off))
        ua_mid = sh.lerp(el, 0.50)
        fa_mid = el.lerp(wr, 0.50)

        add_bone(f"Clavicle.{side}", (sx * 0.035, 0.030, 1.415 + z_off), sh, parent="Chest", roll_axis=(0, -1, 0))
        add_bone(f"UpperArm.{side}", sh, ua_mid, parent=f"Clavicle.{side}", connect=True, roll_axis=(0, -1, 0))
        add_bone(f"UpperArmTwist.{side}", ua_mid, el, parent=f"UpperArm.{side}", connect=True, roll_axis=(0, -1, 0))
        add_bone(f"Forearm.{side}", el, fa_mid, parent=f"UpperArmTwist.{side}", connect=True, roll_axis=(0, -1, 0))
        add_bone(f"ForearmTwist.{side}", fa_mid, wr, parent=f"Forearm.{side}", connect=True, roll_axis=(0, -1, 0))
        add_bone(f"Hand.{side}", wr, (sx * 0.440, -0.090, 0.912 + z_off), parent=f"ForearmTwist.{side}", connect=True, roll_axis=(-sx, 0, 0))

        if side == "R":
            # Exact 3-phalanx articulated right fingers measured from simple_male_humanoid_body_-_by_jeanx.glb!
            # Palm inward normal is +X, so roll_axis=(1, 0, 0) puts local +Z into palm (positive local X rotation curls fingers inward!).
            add_bone("Thumb1.R", (-0.414, -0.116, 0.964), (-0.398, -0.149, 0.946), parent="Hand.R", connect=False, roll_axis=(1, 0, 0))
            add_bone("Thumb2.R", (-0.398, -0.149, 0.946), (-0.386, -0.178, 0.930), parent="Thumb1.R", connect=True, roll_axis=(1, 0, 0))

            finger_chains = [
                ("Index", (-0.440, -0.132, 0.916), (-0.445, -0.144, 0.875), (-0.448, -0.150, 0.850), (-0.449, -0.154, 0.832)),
                ("Middle", (-0.445, -0.106, 0.908), (-0.448, -0.111, 0.862), (-0.449, -0.112, 0.834), (-0.449, -0.113, 0.812)),
                ("Ring", (-0.445, -0.077, 0.906), (-0.444, -0.080, 0.862), (-0.444, -0.080, 0.834), (-0.443, -0.080, 0.813)),
                ("Pinky", (-0.443, -0.044, 0.908), (-0.443, -0.039, 0.872), (-0.443, -0.036, 0.848), (-0.443, -0.033, 0.831)),
            ]
            for fname, p0, p1, p2, p3 in finger_chains:
                add_bone(f"{fname}1.R", p0, p1, parent="Hand.R", connect=False, roll_axis=(1, 0, 0))
                add_bone(f"{fname}2.R", p1, p2, parent=f"{fname}1.R", connect=True, roll_axis=(1, 0, 0))
                add_bone(f"{fname}3.R", p2, p3, parent=f"{fname}2.R", connect=True, roll_axis=(1, 0, 0))
        else:
            add_bone("Fingers.L", (0.440, -0.090, 0.912 + z_off), (0.448, -0.090, 0.812 + z_off), parent="Hand.L", connect=True, roll_axis=(-1, 0, 0))
            add_bone("Thumb.L", (0.414, -0.116, 0.964), (0.386, -0.178, 0.930), parent="Hand.L", connect=False, roll_axis=(-1, 0, 0))

    # TRUE SHAKEHAND GRIP SOCKET (rigidly locked in Hand.R palm crease):
    # - Handle sits diagonally inside the palm crease against inner palm (X = -0.402).
    # - Blade extends out through the thumb/index V-web along the natural hand/forearm line (-Y, -Z),
    #   so when the elbow bends 90 deg forward, the blade points straight along the forearm!
    # - RED forehand face points +X (palm/thumb side); BLACK backhand face points -X (back-of-hand/index side).
    grip_head = vec((-0.406, -0.092, 0.910))
    grip_dir = vec((-0.04, -0.58, -0.81)).normalized()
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
    bpy.ops.object.vertex_group_smooth(group_select_mode="ALL", factor=0.35, repeat=1, expand=0.0)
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
    print("RACKET ATTACHED TO BONE: RacketTilt (locked shakehand grip)")


# ---------------------------------------------------------------------------
# World-Space Pose, 2-Bone Analytical IK, Twist Distribution & Shakehand Lock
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
    return mathutils.Matrix((
        (x.x, y.x, z.x),
        (x.y, y.y, z.y),
        (x.z, y.z, z.z),
    ))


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
    set_pose_bone_world_basis(arm_obj, pb, basis_from_y_and_z(target_y_dir, target_z_hint))


def solve_arm_ik_with_twist(arm_obj, side, target_pos, pole_pos, wrist_palm_normal=None):
    bpy.context.view_layer.update()
    ua_pb = arm_obj.pose.bones[f"UpperArm.{side}"]
    uat_pb = arm_obj.pose.bones[f"UpperArmTwist.{side}"]
    fa_pb = arm_obj.pose.bones[f"Forearm.{side}"]
    fat_pb = arm_obj.pose.bones[f"ForearmTwist.{side}"]

    root = ua_pb.head.copy()
    l1 = ua_pb.bone.length + uat_pb.bone.length
    l2 = fa_pb.bone.length + fat_pb.bone.length

    to_target = target_pos - root
    dist = to_target.length
    d = max(abs(l1 - l2) + 0.015, min((l1 + l2) - 0.008, dist))
    dir_t = to_target.normalized() if dist > 1e-5 else vec((0, -1, 0))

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

    aim_bone_world(arm_obj, f"UpperArm.{side}", upper_dir, bend_dir)
    aim_bone_world(arm_obj, f"UpperArmTwist.{side}", upper_dir, bend_dir)
    aim_bone_world(arm_obj, f"Forearm.{side}", lower_dir, bend_dir)

    # Distribute 55% of forearm pronation/supination twist onto ForearmTwist so the sleeve rotates smoothly with Hand.
    if wrist_palm_normal is not None:
        base_z = (bend_dir - lower_dir * bend_dir.dot(lower_dir))
        base_z = base_z.normalized() if base_z.length > 1e-5 else vec((0, -1, 0))
        target_z = (wrist_palm_normal - lower_dir * wrist_palm_normal.dot(lower_dir))
        if target_z.length > 1e-5:
            target_z.normalize()
            mid_z = base_z.lerp(target_z, 0.55)
            if mid_z.length > 1e-5:
                aim_bone_world(arm_obj, f"ForearmTwist.{side}", lower_dir, mid_z.normalized())
                return
    aim_bone_world(arm_obj, f"ForearmTwist.{side}", lower_dir, bend_dir)


def solve_leg_ik(arm_obj, side, target_pos, pole_pos):
    bpy.context.view_layer.update()
    upper_pb = arm_obj.pose.bones[f"Thigh.{side}"]
    lower_pb = arm_obj.pose.bones[f"Shin.{side}"]

    root = upper_pb.head.copy()
    l1 = upper_pb.bone.length
    l2 = lower_pb.bone.length

    to_target = target_pos - root
    dist = to_target.length
    d = max(abs(l1 - l2) + 0.015, min((l1 + l2) - 0.008, dist))
    dir_t = to_target.normalized() if dist > 1e-5 else vec((0, 0, -1))

    to_pole = pole_pos - root
    bend_dir = to_pole - dir_t * to_pole.dot(dir_t)
    if bend_dir.length < 1e-5:
        bend_dir = vec((0, -1, 0)) - dir_t * vec((0, -1, 0)).dot(dir_t)
    bend_dir.normalize()

    cos_a = max(-1.0, min(1.0, (l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d)))
    sin_a = math.sqrt(max(0.0, 1.0 - cos_a * cos_a))
    mid = root + dir_t * (l1 * cos_a) + bend_dir * (l1 * sin_a)
    end = root + dir_t * d

    aim_bone_world(arm_obj, f"Thigh.{side}", (mid - root).normalized(), bend_dir)
    aim_bone_world(arm_obj, f"Shin.{side}", (end - mid).normalized(), bend_dir)


def apply_true_shakehand_fingers(arm_obj):
    # Keep RacketGrip rigidly locked to Hand.R (identity) so fingers always stay physically clamped around handle.
    grip_pb = arm_obj.pose.bones["RacketGrip"]
    grip_pb.rotation_mode = "QUATERNION"
    grip_pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)

    # Locked 3-phalanx shakehand grip around Joola handle:
    # - Middle, Ring, Pinky wrap tightly underneath the flared wood handle.
    # - Index finger lies flat along the lower edge of the BLACK backhand rubber.
    finger_curls = {
        "Middle1.R": (72.0, 0.0, -4.0),
        "Middle2.R": (84.0, 0.0, 0.0),
        "Middle3.R": (52.0, 0.0, 0.0),
        "Ring1.R": (76.0, 0.0, -2.0),
        "Ring2.R": (86.0, 0.0, 0.0),
        "Ring3.R": (54.0, 0.0, 0.0),
        "Pinky1.R": (78.0, 0.0, 2.0),
        "Pinky2.R": (84.0, 0.0, 0.0),
        "Pinky3.R": (50.0, 0.0, 0.0),
        "Index1.R": (-4.0, -10.0, 14.0),
        "Index2.R": (10.0, 0.0, 4.0),
        "Index3.R": (8.0, 0.0, 0.0),
    }
    for bname, (rx, ry, rz) in finger_curls.items():
        pb = arm_obj.pose.bones[bname]
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = mathutils.Euler((d2r(rx), d2r(ry), d2r(rz)), "XYZ").to_quaternion()

    # Aim Thumb1.R and Thumb2.R geometrically in RacketGrip space so the thumb rests flat
    # against the throat and lower edge of the RED forehand rubber (+grip_z side).
    bpy.context.view_layer.update()
    g_head = grip_pb.head.copy()
    g_mat = grip_pb.matrix.to_3x3()
    g_x = g_mat.col[0].normalized()
    g_y = g_mat.col[1].normalized()
    g_z = g_mat.col[2].normalized()

    t1_pb = arm_obj.pose.bones["Thumb1.R"]
    t1_target = g_head + g_x * 0.026 + g_y * 0.012 + g_z * 0.018
    aim_bone_world(arm_obj, "Thumb1.R", (t1_target - t1_pb.head).normalized(), g_z)

    t2_pb = arm_obj.pose.bones["Thumb2.R"]
    t2_target = g_head + g_x * 0.022 + g_y * 0.056 + g_z * 0.014
    aim_bone_world(arm_obj, "Thumb2.R", (t2_target - t2_pb.head).normalized(), g_z)


def reset_pose(arm_obj):
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
        pb.scale = (1.0, 1.0, 1.0)
    bpy.context.view_layer.update()


def rot_from_pyr(pitch_fwd_deg, yaw_right_deg, roll_right_deg):
    return (
        mathutils.Matrix.Rotation(d2r(-yaw_right_deg), 3, "Z")
        @ mathutils.Matrix.Rotation(d2r(-roll_right_deg), 3, "Y")
        @ mathutils.Matrix.Rotation(d2r(pitch_fwd_deg), 3, "X")
    )


def orient_shakehand_hand_r(arm_obj, blade_tip_dir, red_face_normal, tilt_deg=(0.0, 0.0, 0.0)):
    # Since RacketGrip is rigidly fixed inside Hand.R rest pose, compute exact Hand.R world basis
    # that places RacketGrip's +Y along blade_tip_dir and +Z along red_face_normal,
    # keeping thumb (+X = Y x Z) upright (+Z world) unless explicitly inverted!
    hand_rest = arm_obj.data.bones["Hand.R"].matrix_local.to_3x3()
    grip_rest = arm_obj.data.bones["RacketGrip"].matrix_local.to_3x3()
    grip_in_hand = hand_rest.inverted() @ grip_rest
    target_grip_rot = basis_from_y_and_z(blade_tip_dir, red_face_normal)
    target_hand_rot = target_grip_rot @ grip_in_hand.inverted()
    set_pose_bone_world_basis(arm_obj, arm_obj.pose.bones["Hand.R"], target_hand_rot)

    apply_true_shakehand_fingers(arm_obj)

    tilt_pb = arm_obj.pose.bones["RacketTilt"]
    tilt_pb.rotation_mode = "QUATERNION"
    tilt_pb.rotation_quaternion = mathutils.Euler(
        (d2r(tilt_deg[0]), d2r(tilt_deg[1]), d2r(tilt_deg[2])), "XYZ"
    ).to_quaternion()
    bpy.context.view_layer.update()


def apply_athletic_pose(arm_obj, cfg):
    reset_pose(arm_obj)
    hips_pb = arm_obj.pose.bones["Hips"]
    dx, dy, dz = cfg.get("hips_offset", (0.0, 0.0, -0.10))
    hips_pb.location = hips_pb.bone.matrix_local.to_3x3().inverted() @ vec((dx, dy, dz))

    hp, hy, hr = cfg.get("hips_rot", (10.0, 8.0, 0.0))
    r_hips = rot_from_pyr(hp, hy, hr)
    aim_bone_world(arm_obj, "Hips", r_hips @ vec((0, 0, 1)), r_hips @ vec((0, -1, 0)))

    tp, ty, tr = cfg.get("torso_rot", (18.0, 8.0, 0.0))
    r_spine = rot_from_pyr(hp + tp * 0.45, hy + ty * 0.45, hr + tr * 0.45)
    r_chest = rot_from_pyr(hp + tp, hy + ty, hr + tr)
    aim_bone_world(arm_obj, "Spine", r_spine @ vec((0, 0, 1)), r_spine @ vec((0, -1, 0)))
    aim_bone_world(arm_obj, "Chest", r_chest @ vec((0, 0, 1)), r_chest @ vec((0, -1, 0)))

    head_dir = vec(cfg.get("head_look", (0.0, -1.0, -0.10))).normalized()
    head_up = vec(cfg.get("head_up", (0.0, 0.0, 1.0))).normalized()
    neck_up = (r_chest @ vec((0, 0, 1))).lerp(head_up, 0.55).normalized()
    aim_bone_world(arm_obj, "Neck", neck_up, head_dir)
    aim_bone_world(arm_obj, "Head", head_up, head_dir)

    foot_r = vec(cfg.get("foot_r", (-0.25, 0.12, 0.115)))
    foot_l = vec(cfg.get("foot_l", (0.25, -0.06, 0.115)))
    knee_r_pole = vec(cfg.get("knee_r_pole", (-0.36, -0.55, 0.48)))
    knee_l_pole = vec(cfg.get("knee_l_pole", (0.36, -0.62, 0.48)))
    solve_leg_ik(arm_obj, "R", foot_r, knee_r_pole)
    solve_leg_ik(arm_obj, "L", foot_l, knee_l_pole)

    foot_r_fwd = vec(cfg.get("foot_r_fwd", (-0.28, -0.96, 0.0))).normalized()
    foot_l_fwd = vec(cfg.get("foot_l_fwd", (0.22, -0.97, 0.0))).normalized()
    aim_bone_world(arm_obj, "Foot.R", (foot_r_fwd + vec((0, 0, -0.45))).normalized(), vec((0, 0, 1)))
    aim_bone_world(arm_obj, "Toe.R", foot_r_fwd, vec((0, 0, 1)))
    aim_bone_world(arm_obj, "Foot.L", (foot_l_fwd + vec((0, 0, -0.45))).normalized(), vec((0, 0, 1)))
    aim_bone_world(arm_obj, "Toe.L", foot_l_fwd, vec((0, 0, 1)))

    # Right racket arm with clavicle follow, 2-bone IK + ForearmTwist, and rigid Shakehand Grip!
    hand_r = vec(cfg.get("hand_r", (-0.22, -0.36, 0.94)))
    elbow_r_pole = vec(cfg.get("elbow_r_pole", (-0.48, 0.04, 0.88)))
    racket_tip_dir = vec(cfg.get("racket_tip_dir", (0.58, -0.80, 0.12))).normalized()
    base_red_normal = vec(cfg.get("base_red_normal", (0.05, -1.0, 0.0))).normalized()

    clav_r = arm_obj.pose.bones["Clavicle.R"]
    clav_r_rest = (clav_r.tail - clav_r.head).normalized()
    aim_bone_world(arm_obj, "Clavicle.R", clav_r_rest.lerp((hand_r - clav_r.head).normalized(), 0.16).normalized(), r_chest @ vec((0, -1, 0)))

    solve_arm_ik_with_twist(arm_obj, "R", hand_r, elbow_r_pole, wrist_palm_normal=base_red_normal)
    orient_shakehand_hand_r(arm_obj, racket_tip_dir, base_red_normal, cfg.get("racket_tilt_deg", (0.0, 0.0, 0.0)))

    # Left balance arm
    hand_l = vec(cfg.get("hand_l", (0.26, -0.36, 0.98)))
    elbow_l_pole = vec(cfg.get("elbow_l_pole", (0.48, 0.05, 0.92)))
    clav_l = arm_obj.pose.bones["Clavicle.L"]
    clav_l_rest = (clav_l.tail - clav_l.head).normalized()
    aim_bone_world(arm_obj, "Clavicle.L", clav_l_rest.lerp((hand_l - clav_l.head).normalized(), 0.14).normalized(), r_chest @ vec((0, -1, 0)))
    solve_arm_ik_with_twist(arm_obj, "L", hand_l, elbow_l_pole)

    fa_l = arm_obj.pose.bones["ForearmTwist.L"]
    hand_l_dir = vec(cfg.get("hand_l_dir", (fa_l.tail - fa_l.head).normalized())).normalized()
    hand_l_palm = vec(cfg.get("hand_l_palm", (-0.65, -0.25, -0.70))).normalized()
    aim_bone_world(arm_obj, "Hand.L", hand_l_dir, hand_l_palm)

    pb_fl = arm_obj.pose.bones["Fingers.L"]
    pb_fl.rotation_mode = "QUATERNION"
    pb_fl.rotation_quaternion = mathutils.Euler((d2r(cfg.get("finger_curl_l", 28.0)), 0.0, 0.0), "XYZ").to_quaternion()
    pb_tl = arm_obj.pose.bones["Thumb.L"]
    pb_tl.rotation_mode = "QUATERNION"
    pb_tl.rotation_quaternion = mathutils.Euler((d2r(16.0), 0.0, 0.0), "XYZ").to_quaternion()
    bpy.context.view_layer.update()


# ---------------------------------------------------------------------------
# MediaPipe 3D Pose (.pose.json) -> Blender Rig Retargeter
# ---------------------------------------------------------------------------

def mp_to_blender(lm, yaw_mat, mirror_x=False):
    # MediaPipe pose_world_landmarks: +X right of image (player left when facing camera), +Y down, +Z away from camera.
    # Proper det=+1 mapping to Blender (player faces -Y, left=+X, up=+Z): X=+mp.x, Y=+mp.z, Z=-mp.y.
    x = -lm[0] if mirror_x else lm[0]
    y = lm[2]
    z = -lm[1]
    return yaw_mat @ vec((x, y, z))


def forehand_landmarks(frames, index):
    # The fused front/back views have abrupt depth sign changes at frames 3 and 18.
    # Filter depth more strongly than the visible sweep across the image.
    samples = [frames[max(0, min(index + i, len(frames) - 1))]["landmarks_mp"] for i in range(-2, 3)]
    result = {}
    for name in samples[2]:
        points = [vec(sample[name]) for sample in samples]
        p = (points[1] + 2 * points[2] + points[3]) / 4
        p.z = sum(weight * point.z for weight, point in zip((1, 2, 3, 2, 1), points)) / 9
        result[name] = p
    return result


def forehand_weight_shift(phase):
    # Root-relative landmarks lose the translation between the two planted feet.
    # Ready, load on the right, drive forward, finish over the left, recover.
    keys = [(0, (0, 0, 0.79)), (11, (-0.09, 0.045, 0.735)),
            (19, (0.025, -0.025, 0.79)), (23, (0.085, -0.04, 0.815)),
            (35, (0, 0, 0.79))]
    for (start, a), (end, b) in zip(keys, keys[1:]):
        if phase <= end:
            t = (phase - start) / (end - start)
            return vec(a).lerp(vec(b), t * t * (3 - 2 * t))
    return vec(keys[-1][1])


def retarget_mocap_clip(arm_obj, json_path):
    with open(json_path, "r", encoding="utf-8") as f:
        data = json.load(f)

    action_name = data["action_name"]
    frames = data["frames"]
    if not frames:
        return None

    mirror_x = bool(data.get("mirror_x", False))
    cam_yaw = float(data.get("camera_yaw_deg", 0.0))
    yaw_mat = mathutils.Matrix.Rotation(d2r(cam_yaw), 3, "Z")
    leg_vis_mean = float(data.get("leg_visibility_mean", 0.0))
    use_mocap_legs = leg_vis_mean >= 0.45
    is_loop = bool(data.get("loop", False))

    rig_torso_h = (arm_obj.data.bones["Chest"].tail_local.z - arm_obj.data.bones["Hips"].head_local.z)
    torso_samples = []
    for fr in frames:
        lms = fr["landmarks_mp"]
        l_sh = mp_to_blender(lms["left_shoulder"], yaw_mat, mirror_x)
        r_sh = mp_to_blender(lms["right_shoulder"], yaw_mat, mirror_x)
        l_hp = mp_to_blender(lms["left_hip"], yaw_mat, mirror_x)
        r_hp = mp_to_blender(lms["right_hip"], yaw_mat, mirror_x)
        d = (0.5 * (l_sh + r_sh) - 0.5 * (l_hp + r_hp)).length
        if d > 0.15:
            torso_samples.append(d)
    scale = (rig_torso_h / (sum(torso_samples) / len(torso_samples))) if torso_samples else 1.0
    scale = max(0.75, min(1.35, scale))

    shot_mode = data.get("default_shot_mode", "DRIVE")
    top_in = float(data.get("default_topspin", 0.0))
    side_in = float(data.get("default_sidespin", 0.0))
    base_tilt_y = 40.0 * top_in if shot_mode == "DRIVE" else (-44.0 if shot_mode in ("CHOP", "PUSH") else 6.0)
    base_tilt_x = -26.0 * side_in
    peak_tilt = (base_tilt_x, base_tilt_y, 10.0 * side_in)

    rest_hips_z = arm_obj.data.bones["Hips"].head_local.z
    rig_arm_len_r = (
        arm_obj.data.bones["UpperArm.R"].length
        + arm_obj.data.bones["UpperArmTwist.R"].length
        + arm_obj.data.bones["Forearm.R"].length
        + arm_obj.data.bones["ForearmTwist.R"].length
    )
    rig_arm_len_l = (
        arm_obj.data.bones["UpperArm.L"].length
        + arm_obj.data.bones["UpperArmTwist.L"].length
        + arm_obj.data.bones["Forearm.L"].length
        + arm_obj.data.bones["ForearmTwist.L"].length
    )

    existing = bpy.data.actions.get(action_name)
    if existing is not None:
        bpy.data.actions.remove(existing, do_unlink=True)
    for t in list(arm_obj.animation_data.nla_tracks):
        if t.name == action_name:
            arm_obj.animation_data.nla_tracks.remove(t)

    action = bpy.data.actions.new(name=action_name)
    action.use_fake_user = True
    arm_obj.animation_data.action = action

    n_frames = len(frames)
    forehand = action_name == "fh_drive_topspin"
    for idx, fr in enumerate(frames):
        bpy.context.scene.frame_set(idx)
        reset_pose(arm_obj)
        lms = forehand_landmarks(frames, idx) if forehand else fr["landmarks_mp"]

        def pt(name):
            return mp_to_blender(lms[name], yaw_mat, mirror_x) * scale

        l_hip, r_hip = pt("left_hip"), pt("right_hip")
        l_sh, r_sh = pt("left_shoulder"), pt("right_shoulder")
        l_el, r_el = pt("left_elbow"), pt("right_elbow")
        l_wr, r_wr = pt("left_wrist"), pt("right_wrist")
        l_kn, r_kn = pt("left_knee"), pt("right_knee")
        l_an, r_an = pt("left_ankle"), pt("right_ankle")
        l_hl, r_hl = pt("left_heel"), pt("right_heel")
        l_fi, r_fi = pt("left_foot_index"), pt("right_foot_index")
        nose = pt("nose")

        if mirror_x:
            l_hip, r_hip = r_hip, l_hip
            l_sh, r_sh = r_sh, l_sh
            l_el, r_el = r_el, l_el
            l_wr, r_wr = r_wr, l_wr
            l_kn, r_kn = r_kn, l_kn
            l_an, r_an = r_an, l_an
            l_hl, r_hl = r_hl, l_hl
            l_fi, r_fi = r_fi, l_fi

        hip_mid = 0.5 * (l_hip + r_hip)
        sh_mid = 0.5 * (l_sh + r_sh)

        if forehand:
            hips_world_x, hips_world_y, hips_world_z = forehand_weight_shift(35 * idx / max(n_frames - 1, 1))
        elif use_mocap_legs:
            ankle_mid = 0.5 * (l_an + r_an)
            hips_world_x = max(-0.20, min(0.20, -(ankle_mid.x - hip_mid.x) * 0.90))
            hips_world_y = max(-0.20, min(0.20, -(ankle_mid.y - hip_mid.y) * 0.90))
            mp_leg_r = (r_kn - r_hip).length + (r_an - r_kn).length
            mp_leg_l = (l_kn - l_hip).length + (l_an - l_kn).length
            rig_leg_len = arm_obj.data.bones["Thigh.R"].length + arm_obj.data.bones["Shin.R"].length
            leg_scale = max(0.80, min(1.05, rig_leg_len / max(0.5 * (mp_leg_r + mp_leg_l), 0.3)))
            lowest_ankle_z = min(l_an.z, r_an.z)
            hip_drop = (hip_mid.z - lowest_ankle_z) * leg_scale
            hips_world_z = max(0.64, min(rest_hips_z - 0.08, 0.115 + hip_drop))
        else:
            hips_world_x = 0.0
            hips_world_y = 0.0
            hips_world_z = rest_hips_z - 0.11

        world_shift = vec((hips_world_x, hips_world_y, hips_world_z)) - hip_mid
        hips_pb = arm_obj.pose.bones["Hips"]
        hips_delta_world = vec((hips_world_x, hips_world_y, hips_world_z - rest_hips_z))
        hips_pb.location = hips_pb.bone.matrix_local.to_3x3().inverted() @ hips_delta_world

        torso_up = (sh_mid - hip_mid)
        torso_up = torso_up.normalized() if torso_up.length > 1e-4 else vec((0, 0, 1))
        hip_left_vec = (l_hip - r_hip)
        hip_fwd = hip_left_vec.cross(torso_up)
        if hip_fwd.length < 1e-4:
            hip_fwd = vec((0, -1, 0))
        else:
            hip_fwd.normalize()
            if hip_fwd.y > 0.35:
                hip_fwd = -hip_fwd

        sh_left_vec = (l_sh - r_sh)
        sh_fwd = sh_left_vec.cross(torso_up)
        if sh_fwd.length < 1e-4:
            sh_fwd = hip_fwd
        else:
            sh_fwd.normalize()
            if sh_fwd.y > 0.35:
                sh_fwd = -sh_fwd

        aim_bone_world(arm_obj, "Hips", torso_up, hip_fwd)
        aim_bone_world(arm_obj, "Spine", torso_up, hip_fwd.lerp(sh_fwd, 0.45).normalized())
        aim_bone_world(arm_obj, "Chest", torso_up, sh_fwd)

        head_up = (nose - sh_mid)
        head_up = head_up.normalized() if head_up.length > 1e-4 else vec((0, 0, 1))
        head_fwd = vec((0.0, -1.0, -0.06)).lerp(sh_fwd, 0.15).normalized()
        aim_bone_world(arm_obj, "Neck", torso_up.lerp(vec((0, 0, 1)), 0.40).normalized(), head_fwd)
        aim_bone_world(arm_obj, "Head", vec((0, 0, 1)).lerp(torso_up, 0.25).normalized(), head_fwd)

        if forehand:
            solve_leg_ik(arm_obj, "R", vec((-0.28, 0.12, 0.115)), vec((-0.38 + hips_world_x, -0.48, 0.46)))
            solve_leg_ik(arm_obj, "L", vec((0.28, -0.10, 0.115)), vec((0.34 + hips_world_x, -0.57, 0.46)))
        elif use_mocap_legs:
            stance_scale_x = 0.96
            fr_rel = r_an - hip_mid
            fl_rel = l_an - hip_mid
            fr_pos = vec((hips_world_x + fr_rel.x * stance_scale_x, hips_world_y + fr_rel.y, max(0.115, hips_world_z + fr_rel.z * leg_scale)))
            fl_pos = vec((hips_world_x + fl_rel.x * stance_scale_x, hips_world_y + fl_rel.y, max(0.115, hips_world_z + fl_rel.z * leg_scale)))
            kr_pole = vec((hips_world_x + (r_kn.x - hip_mid.x) * stance_scale_x, hips_world_y + (r_kn.y - hip_mid.y) - 0.26, hips_world_z + (r_kn.z - hip_mid.z) * leg_scale))
            kl_pole = vec((hips_world_x + (l_kn.x - hip_mid.x) * stance_scale_x, hips_world_y + (l_kn.y - hip_mid.y) - 0.26, hips_world_z + (l_kn.z - hip_mid.z) * leg_scale))
            solve_leg_ik(arm_obj, "R", fr_pos, kr_pole)
            solve_leg_ik(arm_obj, "L", fl_pos, kl_pole)
        else:
            solve_leg_ik(arm_obj, "R", vec((-0.25, 0.12, 0.115)), vec((-0.36, -0.55, 0.48)))
            solve_leg_ik(arm_obj, "L", vec((0.25, -0.06, 0.115)), vec((0.36, -0.62, 0.48)))

        # Compute realistic foot yaw anchored to hip rotation + mocap toe vector, clamped to natural stance angles.
        hip_yaw_deg = math.degrees(math.atan2(-hip_fwd.x, -hip_fwd.y))
        def clamped_foot_dir(heel, toe, min_yaw_deg, max_yaw_deg, bias_yaw_deg):
            d = vec((toe.x - heel.x, toe.y - heel.y, 0.0))
            if d.length >= 0.03:
                raw_yaw = math.degrees(math.atan2(-d.x, -d.y))
                yaw = 0.35 * raw_yaw + 0.65 * bias_yaw_deg
            else:
                yaw = bias_yaw_deg
            yaw = max(min_yaw_deg, min(max_yaw_deg, yaw))
            rad = d2r(yaw)
            return vec((-math.sin(rad), -math.cos(rad), 0.0)).normalized()

        foot_r_fwd = clamped_foot_dir(r_hl, r_fi, 16.0, 44.0, 28.0 + max(-10.0, min(14.0, hip_yaw_deg * 0.45)))
        foot_l_fwd = clamped_foot_dir(l_hl, l_fi, -32.0, -10.0, -20.0 + max(-8.0, min(8.0, hip_yaw_deg * 0.25)))
        if forehand:
            foot_r_fwd = vec((-0.42, -0.91, 0))
            foot_l_fwd = vec((0.27, -0.96, 0))
        aim_bone_world(arm_obj, "Foot.R", (foot_r_fwd + vec((0, 0, -0.42))).normalized(), vec((0, 0, 1)))
        aim_bone_world(arm_obj, "Toe.R", foot_r_fwd, vec((0, 0, 1)))
        aim_bone_world(arm_obj, "Foot.L", (foot_l_fwd + vec((0, 0, -0.42))).normalized(), vec((0, 0, 1)))
        aim_bone_world(arm_obj, "Toe.L", foot_l_fwd, vec((0, 0, 1)))

        # Clavicle follow + shoulder-proportional arm IK so elbow bends match mocap angles on our mesh proportions.
        clav_r = arm_obj.pose.bones["Clavicle.R"]
        r_wr_rel_dir = (r_wr - r_sh).normalized() if (r_wr - r_sh).length > 1e-4 else vec((0, -1, 0))
        aim_bone_world(arm_obj, "Clavicle.R", (clav_r.tail - clav_r.head).normalized().lerp(r_wr_rel_dir, 0.18).normalized(), sh_fwd)

        bpy.context.view_layer.update()
        rig_sh_r = arm_obj.pose.bones["UpperArm.R"].head.copy()
        mp_arm_r = (r_el - r_sh).length + (r_wr - r_el).length
        scale_r = max(0.88, min(1.06, rig_arm_len_r / mp_arm_r)) if mp_arm_r > 0.15 else 1.0
        r_el_target = rig_sh_r + (r_el - r_sh) * scale_r
        r_wr_target = rig_sh_r + (r_wr - r_sh) * scale_r
        if forehand:
            sweep = math.exp(-((idx / max(n_frames - 1, 1) - 0.51) / 0.11) ** 2)
            r_wr_target.y -= 0.14 * sweep
            r_el_target.y += 0.12 * (1.0 - sweep)

        forearm_dir_r = (r_wr_target - r_el_target)
        forearm_dir_r = forearm_dir_r.normalized() if forearm_dir_r.length > 1e-4 else vec((-0.4, -0.9, 0.1)).normalized()
        # Natural shakehand wrist posture: keep blade upright on high follow-through/recovery and closed through contact.
        blade_dir_r = forearm_dir_r.copy()
        if r_wr_target.z > hips_world_z + 0.28 and blade_dir_r.z > -0.15:
            blade_dir_r = (blade_dir_r + vec((0.0, 0.0, 0.34))).normalized()
        red_face_norm = vec((0.0, 0.0, 1.0)).cross(blade_dir_r)
        # Smooth forearm pronation fallback: outward right side (F4) faces forward-inward; crossed in front of brow (F5) faces player forehead.
        t_cross = max(0.0, min(1.0, (r_wr_target.x - (-0.32)) / 0.24))
        side_fwd = vec((0.55, -0.83, 0.0)).normalized()
        brow_back = vec((0.25, 0.96, 0.0)).normalized()
        pronation_ref = side_fwd.lerp(brow_back, t_cross).normalized()
        if red_face_norm.length < 0.06:
            red_face_norm = pronation_ref
        elif red_face_norm.length < 0.45:
            t_stab = (0.45 - red_face_norm.length) / 0.39
            red_face_norm = red_face_norm.normalized().lerp(pronation_ref, t_stab).normalized()
        else:
            red_face_norm.normalize()

        u = (idx / float(max(n_frames - 1, 1)))
        if is_loop:
            tilt_env = 1.0
        else:
            # Close the blade strongest through backswing & contact sweep (u=0.20..0.55), then relax into upright salute!
            contact_bell = math.exp(-((u - (0.51 if forehand else 0.42)) / 0.22) ** 2)
            vert_relax = max(0.25, 1.0 - max(0.0, blade_dir_r.z - 0.45) * 1.35)
            tilt_env = contact_bell * vert_relax
        frame_tilt = (peak_tilt[0] * tilt_env, peak_tilt[1] * tilt_env, peak_tilt[2] * tilt_env)

        solve_arm_ik_with_twist(arm_obj, "R", r_wr_target, r_el_target, wrist_palm_normal=red_face_norm)
        orient_shakehand_hand_r(arm_obj, blade_dir_r, red_face_norm, frame_tilt)

        clav_l = arm_obj.pose.bones["Clavicle.L"]
        l_wr_rel_dir = (l_wr - l_sh).normalized() if (l_wr - l_sh).length > 1e-4 else vec((0, -1, 0))
        aim_bone_world(arm_obj, "Clavicle.L", (clav_l.tail - clav_l.head).normalized().lerp(l_wr_rel_dir, 0.14).normalized(), sh_fwd)

        bpy.context.view_layer.update()
        rig_sh_l = arm_obj.pose.bones["UpperArm.L"].head.copy()
        mp_arm_l = (l_el - l_sh).length + (l_wr - l_el).length
        scale_l = max(0.80, min(1.15, rig_arm_len_l / mp_arm_l)) if mp_arm_l > 0.15 else 1.0
        l_wr_target = rig_sh_l + (l_wr - l_sh) * scale_l
        l_wr_target.x = min(rig_sh_l.x + 0.14, l_wr_target.x)
        l_wr_target.y = min(rig_sh_l.y - 0.16, l_wr_target.y)
        l_el_mp = rig_sh_l + (l_el - l_sh) * scale_l
        l_el_natural = 0.5 * (rig_sh_l + l_wr_target) + vec((0.12, 0.24, -0.34))
        l_el_target = l_el_mp.lerp(l_el_natural, 0.58)

        solve_arm_ik_with_twist(arm_obj, "L", l_wr_target, l_el_target)
        fa_l = arm_obj.pose.bones["ForearmTwist.L"]
        aim_bone_world(arm_obj, "Hand.L", (fa_l.tail - fa_l.head).normalized(), vec((-0.65, -0.25, -0.70)).normalized())
        arm_obj.pose.bones["Fingers.L"].rotation_quaternion = mathutils.Euler((d2r(28.0), 0.0, 0.0), "XYZ").to_quaternion()
        arm_obj.pose.bones["Thumb.L"].rotation_quaternion = mathutils.Euler((d2r(16.0), 0.0, 0.0), "XYZ").to_quaternion()

        for pb in arm_obj.pose.bones:
            pb.keyframe_insert(data_path="rotation_quaternion", frame=idx)
            if pb.name == "Hips":
                pb.keyframe_insert(data_path="location", frame=idx)

    track = arm_obj.animation_data.nla_tracks.new()
    track.name = action_name
    strip = track.strips.new(name=action_name, start=0, action=action)
    strip.action_frame_start = 0
    strip.action_frame_end = max(1, n_frames - 1)
    track.mute = True
    print(f"RETARGETED MOCAP ACTION: {action_name} ({n_frames} frames, legs={'mocap' if use_mocap_legs else 'grounded_ik'})")
    return action_name


# ---------------------------------------------------------------------------
# Baseline 25 Actions (Replaced Automatically by Any Matching .pose.json Clip)
# ---------------------------------------------------------------------------

READY = {
    "hips_offset": (0.0, 0.02, -0.17),
    "hips_rot": (16.0, 10.0, 0.0),
    "torso_rot": (16.0, 8.0, 0.0),
    "head_look": (0.0, -1.0, -0.10),
    "foot_r": (-0.32, 0.14, 0.115),
    "foot_l": (0.31, -0.12, 0.115),
    "foot_r_fwd": (-0.42, -0.90, 0.0),
    "foot_l_fwd": (0.30, -0.95, 0.0),
    "knee_r_pole": (-0.40, -0.60, 0.45),
    "knee_l_pole": (0.38, -0.68, 0.45),
    "hand_r": (-0.30, -0.36, 0.88),
    "elbow_r_pole": (-0.42, 0.04, 0.90),
    "racket_tip_dir": (-0.40, -0.89, 0.18),
    "base_red_normal": (0.89, -0.40, 0.06),
    "racket_tilt_deg": (0.0, 0.0, 0.0),
    "hand_l": (0.20, -0.38, 0.92),
    "elbow_l_pole": (0.40, 0.08, 0.92),
    "hand_l_palm": (-0.65, -0.25, -0.70),
    "finger_curl_l": 28.0,
}


def merge_cfg(base, patch):
    out = dict(base)
    out.update(patch)
    return out


def interpolate_cfg_at_frame(keyframes, frame):
    if frame <= keyframes[0][0]:
        return keyframes[0][1]
    if frame >= keyframes[-1][0]:
        return keyframes[-1][1]
    for i in range(len(keyframes) - 1):
        f0, c0 = keyframes[i]
        f1, c1 = keyframes[i + 1]
        if f0 <= frame <= f1:
            if f1 == f0:
                return c0
            u = (frame - f0) / float(f1 - f0)
            # Cosine ease-in-out preserves athletic inertia and prevents robotic linear direction reversals.
            s = 0.5 - 0.5 * math.cos(math.pi * u)
            out = {}
            for k in c0.keys():
                v0 = c0[k]
                v1 = c1.get(k, v0)
                if isinstance(v0, tuple):
                    out[k] = tuple(v0[j] + (v1[j] - v0[j]) * s for j in range(len(v0)))
                elif isinstance(v0, (int, float)):
                    out[k] = v0 + (v1 - v0) * s
                else:
                    out[k] = v0
            for k in c1.keys():
                if k not in out:
                    out[k] = c1[k]
            return out
    return keyframes[-1][1]


def build_baseline_specs():
    specs = []
    specs.append(("idle_ready", 42, [
        (0, READY),
        (11, merge_cfg(READY, {"hips_offset": (0.01, 0.01, -0.195), "torso_rot": (18.0, 8.0, 0.0), "hand_r": (-0.31, -0.37, 0.855), "hand_l": (0.21, -0.39, 0.90)})),
        (21, merge_cfg(READY, {"hips_offset": (0.0, 0.02, -0.165), "torso_rot": (15.5, 7.0, 0.0), "hand_r": (-0.29, -0.36, 0.89), "hand_l": (0.19, -0.37, 0.93)})),
        (32, merge_cfg(READY, {"hips_offset": (-0.01, 0.01, -0.190), "torso_rot": (17.5, 9.0, 0.0), "hand_r": (-0.31, -0.37, 0.86), "hand_l": (0.20, -0.38, 0.905)})),
        (42, READY),
    ]))
    aim = merge_cfg(READY, {
        "hips_offset": (0.0, -0.02, -0.20), "hips_rot": (18.0, 14.0, 0.0), "torso_rot": (18.0, 12.0, 0.0),
        "foot_r": (-0.34, 0.16, 0.115), "foot_l": (0.33, -0.14, 0.115),
        "hand_r": (-0.32, -0.38, 0.85), "racket_tip_dir": (-0.46, -0.87, 0.14), "base_red_normal": (0.87, -0.46, 0.06), "racket_tilt_deg": (0.0, 12.0, 0.0),
    })
    specs.append(("aim_lock", 24, [(0, aim), (12, merge_cfg(aim, {"hips_offset": (0.0, -0.02, -0.215)})), (24, aim)]))
    focus = merge_cfg(READY, {
        "hips_offset": (0.0, -0.04, -0.24), "hips_rot": (20.0, 18.0, 0.0), "torso_rot": (20.0, 16.0, 0.0),
        "foot_r": (-0.36, 0.18, 0.115), "foot_l": (0.35, -0.15, 0.115),
        "hand_r": (-0.33, -0.42, 0.82), "racket_tip_dir": (-0.50, -0.85, 0.16), "base_red_normal": (0.85, -0.50, 0.06), "racket_tilt_deg": (0.0, 14.0, 0.0),
    })
    specs.append(("focus_ready", 30, [(0, focus), (15, merge_cfg(focus, {"hips_offset": (0.0, -0.04, -0.26)})), (30, focus)]))

    specs.append(("walk_forward", 20, [
        (0, READY),
        (5, merge_cfg(READY, {"hips_offset": (-0.02, -0.05, -0.15), "torso_rot": (20.0, 6.0, 2.0), "foot_r": (-0.28, -0.04, 0.175), "foot_l": (0.30, -0.02, 0.115), "hand_r": (-0.28, -0.42, 0.87)})),
        (10, merge_cfg(READY, {"hips_offset": (0.0, -0.06, -0.19), "torso_rot": (22.0, 8.0, 0.0), "foot_r": (-0.28, -0.08, 0.115), "foot_l": (0.30, 0.04, 0.115), "hand_r": (-0.27, -0.44, 0.85)})),
        (15, merge_cfg(READY, {"hips_offset": (0.02, -0.05, -0.15), "torso_rot": (20.0, 10.0, -2.0), "foot_l": (0.28, -0.20, 0.175), "foot_r": (-0.30, 0.08, 0.115), "hand_r": (-0.30, -0.40, 0.88)})),
        (20, READY),
    ]))
    specs.append(("walk_back", 20, [
        (0, READY),
        (5, merge_cfg(READY, {"hips_offset": (-0.02, 0.07, -0.15), "torso_rot": (14.0, 10.0, 2.0), "foot_r": (-0.30, 0.28, 0.175), "foot_l": (0.30, -0.16, 0.115), "hand_r": (-0.32, -0.32, 0.89)})),
        (10, merge_cfg(READY, {"hips_offset": (0.0, 0.08, -0.19), "torso_rot": (15.0, 8.0, 0.0), "foot_r": (-0.31, 0.26, 0.115), "foot_l": (0.30, -0.10, 0.115)})),
        (15, merge_cfg(READY, {"hips_offset": (0.02, 0.07, -0.15), "torso_rot": (14.0, 6.0, -2.0), "foot_l": (0.30, 0.06, 0.175), "foot_r": (-0.32, 0.16, 0.115), "hand_r": (-0.30, -0.34, 0.88)})),
        (20, READY),
    ]))
    specs.append(("walk_left", 18, [
        (0, READY),
        (5, merge_cfg(READY, {"hips_offset": (0.07, 0.01, -0.15), "hips_rot": (16.0, 4.0, -7.0), "torso_rot": (16.0, 2.0, -5.0), "foot_l": (0.44, -0.12, 0.165), "foot_r": (-0.24, 0.14, 0.115), "hand_r": (-0.20, -0.38, 0.89)})),
        (10, merge_cfg(READY, {"hips_offset": (0.10, 0.01, -0.20), "hips_rot": (17.0, 2.0, -5.0), "foot_l": (0.42, -0.12, 0.115), "foot_r": (-0.16, 0.14, 0.155), "hand_r": (-0.18, -0.39, 0.86)})),
        (14, merge_cfg(READY, {"hips_offset": (0.04, 0.02, -0.18), "hips_rot": (16.0, 7.0, -2.0), "foot_l": (0.34, -0.12, 0.115), "foot_r": (-0.26, 0.14, 0.115)})),
        (18, READY),
    ]))
    specs.append(("walk_right", 18, [
        (0, READY),
        (5, merge_cfg(READY, {"hips_offset": (-0.07, 0.02, -0.15), "hips_rot": (16.0, 16.0, 7.0), "torso_rot": (16.0, 14.0, 5.0), "foot_r": (-0.45, 0.14, 0.165), "foot_l": (0.24, -0.12, 0.115), "hand_r": (-0.38, -0.34, 0.88)})),
        (10, merge_cfg(READY, {"hips_offset": (-0.10, 0.02, -0.20), "hips_rot": (17.0, 18.0, 5.0), "foot_r": (-0.43, 0.14, 0.115), "foot_l": (0.16, -0.12, 0.155), "hand_r": (-0.40, -0.34, 0.85)})),
        (14, merge_cfg(READY, {"hips_offset": (-0.04, 0.02, -0.18), "hips_rot": (16.0, 13.0, 2.0), "foot_r": (-0.35, 0.14, 0.115), "foot_l": (0.26, -0.12, 0.115)})),
        (18, READY),
    ]))
    specs.append(("sidestep_right", 22, [
        (0, READY),
        (4, merge_cfg(READY, {"hips_offset": (-0.06, 0.04, -0.23), "hips_rot": (18.0, 22.0, 10.0), "torso_rot": (18.0, 16.0, 8.0), "foot_r": (-0.46, 0.16, 0.16), "foot_l": (0.22, -0.10, 0.115), "hand_r": (-0.44, -0.26, 0.84), "elbow_r_pole": (-0.58, 0.14, 0.88)})),
        (9, merge_cfg(READY, {"hips_offset": (-0.22, 0.02, -0.26), "hips_rot": (20.0, 34.0, 16.0), "torso_rot": (20.0, 26.0, 12.0), "foot_r": (-0.56, 0.16, 0.115), "foot_l": (0.04, -0.08, 0.155), "knee_r_pole": (-0.64, -0.58, 0.42), "knee_l_pole": (0.08, -0.58, 0.40), "hand_r": (-0.60, -0.24, 0.82), "elbow_r_pole": (-0.74, 0.18, 0.84), "racket_tip_dir": (-0.68, -0.70, 0.16), "base_red_normal": (0.70, -0.68, 0.08), "hand_l": (0.04, -0.44, 0.88)})),
        (14, merge_cfg(READY, {"hips_offset": (-0.18, 0.02, -0.24), "hips_rot": (18.0, 26.0, 11.0), "torso_rot": (18.0, 20.0, 8.0), "foot_r": (-0.50, 0.15, 0.115), "foot_l": (0.14, -0.10, 0.115), "hand_r": (-0.52, -0.32, 0.84), "elbow_r_pole": (-0.66, 0.10, 0.86), "racket_tip_dir": (-0.60, -0.78, 0.16), "base_red_normal": (0.78, -0.60, 0.08)})),
        (22, READY),
    ]))
    specs.append(("sidestep_left", 22, [
        (0, READY),
        (4, merge_cfg(READY, {"hips_offset": (0.06, 0.01, -0.23), "hips_rot": (18.0, -8.0, -10.0), "torso_rot": (18.0, -8.0, -8.0), "foot_l": (0.46, -0.12, 0.16), "foot_r": (-0.22, 0.14, 0.115), "hand_r": (-0.08, -0.42, 0.86), "elbow_r_pole": (-0.32, -0.06, 0.86)})),
        (9, merge_cfg(READY, {"hips_offset": (0.22, -0.02, -0.26), "hips_rot": (20.0, -22.0, -16.0), "torso_rot": (20.0, -18.0, -12.0), "foot_l": (0.56, -0.14, 0.115), "foot_r": (-0.04, 0.12, 0.155), "knee_l_pole": (0.64, -0.62, 0.42), "knee_r_pole": (-0.08, -0.52, 0.40), "hand_r": (0.12, -0.46, 0.84), "elbow_r_pole": (-0.22, -0.14, 0.82), "racket_tip_dir": (0.78, -0.60, 0.12), "base_red_normal": (0.60, 0.78, 0.08), "hand_l": (0.40, -0.24, 0.90)})),
        (14, merge_cfg(READY, {"hips_offset": (0.16, -0.01, -0.23), "hips_rot": (18.0, -14.0, -10.0), "torso_rot": (18.0, -12.0, -8.0), "foot_l": (0.48, -0.13, 0.115), "foot_r": (-0.14, 0.13, 0.115), "hand_r": (0.04, -0.44, 0.86), "racket_tip_dir": (0.72, -0.68, 0.12), "base_red_normal": (0.68, 0.72, 0.08)})),
        (22, READY),
    ]))
    specs.append(("dive_right", 34, [
        (0, READY),
        (4, merge_cfg(READY, {"hips_offset": (-0.12, 0.0, -0.26), "hips_rot": (20.0, 22.0, 14.0), "torso_rot": (18.0, 16.0, 12.0), "foot_r": (-0.52, 0.02, 0.17), "foot_l": (0.24, 0.04, 0.115), "hand_r": (-0.64, -0.34, 0.80)})),
        (11, merge_cfg(READY, {"hips_offset": (-0.38, -0.06, -0.41), "hips_rot": (28.0, 32.0, 30.0), "torso_rot": (24.0, 22.0, 22.0), "head_look": (-0.32, -0.92, -0.20), "foot_r": (-0.72, -0.16, 0.115), "foot_l": (0.22, 0.24, 0.135), "foot_r_fwd": (-0.64, -0.76, 0.0), "knee_r_pole": (-0.82, -0.60, 0.40), "knee_l_pole": (0.14, -0.42, 0.30), "hand_r": (-1.04, -0.48, 0.70), "elbow_r_pole": (-0.76, 0.10, 0.84), "racket_tip_dir": (-0.82, -0.52, 0.24), "base_red_normal": (0.52, -0.82, 0.18), "racket_tilt_deg": (0.0, -32.0, 0.0), "hand_l": (0.16, 0.18, 0.84), "elbow_l_pole": (0.36, 0.38, 0.90)})),
        (17, merge_cfg(READY, {"hips_offset": (-0.40, -0.04, -0.43), "hips_rot": (26.0, 28.0, 28.0), "torso_rot": (22.0, 18.0, 20.0), "foot_r": (-0.74, -0.14, 0.115), "foot_l": (0.16, 0.22, 0.125), "knee_r_pole": (-0.84, -0.58, 0.38), "knee_l_pole": (0.10, -0.44, 0.32), "hand_r": (-0.98, -0.46, 0.74), "elbow_r_pole": (-0.74, 0.10, 0.84), "racket_tip_dir": (-0.78, -0.58, 0.24), "base_red_normal": (0.58, -0.78, 0.16), "racket_tilt_deg": (0.0, -28.0, 0.0), "hand_l": (0.22, 0.10, 0.84)})),
        (25, merge_cfg(READY, {"hips_offset": (-0.18, 0.0, -0.26), "hips_rot": (18.0, 16.0, 12.0), "torso_rot": (18.0, 12.0, 8.0), "foot_r": (-0.48, 0.06, 0.115), "foot_l": (0.24, -0.04, 0.115), "hand_r": (-0.54, -0.36, 0.84), "racket_tip_dir": (-0.54, -0.82, 0.18), "base_red_normal": (0.82, -0.54, 0.08)})),
        (34, READY),
    ]))
    specs.append(("dive_left", 34, [
        (0, READY),
        (4, merge_cfg(READY, {"hips_offset": (0.12, 0.0, -0.26), "hips_rot": (20.0, -18.0, -14.0), "torso_rot": (18.0, -16.0, -12.0), "foot_l": (0.52, -0.04, 0.17), "foot_r": (-0.24, 0.10, 0.115), "hand_r": (0.20, -0.48, 0.82)})),
        (11, merge_cfg(READY, {"hips_offset": (0.38, -0.06, -0.41), "hips_rot": (28.0, -36.0, -30.0), "torso_rot": (24.0, -26.0, -22.0), "head_look": (0.32, -0.92, -0.20), "foot_l": (0.72, -0.16, 0.115), "foot_r": (-0.22, 0.24, 0.135), "foot_l_fwd": (0.64, -0.76, 0.0), "knee_l_pole": (0.82, -0.60, 0.40), "knee_r_pole": (-0.14, -0.42, 0.30), "hand_r": (0.54, -0.60, 0.72), "elbow_r_pole": (0.12, -0.12, 0.82), "racket_tip_dir": (0.86, -0.44, 0.22), "base_red_normal": (0.44, 0.86, 0.14), "racket_tilt_deg": (0.0, 30.0, 0.0), "hand_l": (0.68, 0.20, 0.80), "elbow_l_pole": (0.62, 0.42, 0.90)})),
        (17, merge_cfg(READY, {"hips_offset": (0.40, -0.04, -0.43), "hips_rot": (26.0, -32.0, -28.0), "torso_rot": (22.0, -22.0, -20.0), "foot_l": (0.74, -0.14, 0.115), "foot_r": (-0.16, 0.22, 0.125), "knee_l_pole": (0.84, -0.58, 0.38), "knee_r_pole": (-0.10, -0.44, 0.32), "hand_r": (0.48, -0.56, 0.76), "elbow_r_pole": (0.10, -0.12, 0.84), "racket_tip_dir": (0.82, -0.52, 0.22), "base_red_normal": (0.52, 0.82, 0.12), "racket_tilt_deg": (0.0, 26.0, 0.0), "hand_l": (0.62, 0.14, 0.82)})),
        (25, merge_cfg(READY, {"hips_offset": (0.18, 0.0, -0.26), "hips_rot": (18.0, -16.0, -12.0), "torso_rot": (18.0, -12.0, -8.0), "foot_l": (0.48, -0.08, 0.115), "foot_r": (-0.24, 0.10, 0.115), "hand_r": (0.12, -0.44, 0.86), "racket_tip_dir": (0.64, -0.76, 0.12), "base_red_normal": (0.76, 0.64, 0.08)})),
        (34, READY),
    ]))
    specs.append(("fh_drive_topspin", 26, [
        (0, READY),
        (7, merge_cfg(READY, {"hips_offset": (-0.06, 0.06, -0.17), "hips_rot": (16.0, 38.0, 6.0), "torso_rot": (22.0, 34.0, 6.0), "foot_r": (-0.28, 0.18, 0.115), "foot_l": (0.24, -0.08, 0.115), "hand_r": (-0.54, 0.12, 0.76), "elbow_r_pole": (-0.56, 0.30, 0.96), "racket_tip_dir": (-0.82, -0.35, -0.45), "base_red_normal": (0.35, -0.92, 0.12), "racket_tilt_deg": (0.0, 32.0, 0.0), "hand_l": (0.08, -0.42, 0.98)})),
        (13, merge_cfg(READY, {"hips_offset": (0.03, -0.04, -0.07), "hips_rot": (10.0, -8.0, -2.0), "torso_rot": (14.0, -14.0, -2.0), "hand_r": (-0.30, -0.48, 0.98), "elbow_r_pole": (-0.52, -0.08, 0.86), "racket_tip_dir": (-0.72, -0.66, 0.20), "base_red_normal": (0.64, -0.74, 0.12), "racket_tilt_deg": (0.0, 38.0, 0.0), "hand_l": (0.34, -0.14, 0.96)})),
        (19, merge_cfg(READY, {"hips_offset": (0.05, -0.06, -0.04), "hips_rot": (6.0, -28.0, -4.0), "torso_rot": (8.0, -26.0, -4.0), "hand_r": (0.06, -0.42, 1.38), "elbow_r_pole": (-0.34, -0.25, 1.05), "racket_tip_dir": (-0.32, -0.68, 0.66), "base_red_normal": (0.82, -0.55, 0.12), "racket_tilt_deg": (0.0, 32.0, 0.0), "hand_l": (0.36, 0.04, 0.92)})),
        (26, READY),
    ]))
    specs.append(("bh_drive_topspin", 26, [
        (0, READY),
        (6, merge_cfg(READY, {"hips_offset": (0.04, 0.03, -0.23), "hips_rot": (20.0, -10.0, -4.0), "torso_rot": (22.0, -12.0, -4.0), "foot_r": (-0.30, 0.10, 0.115), "foot_l": (0.32, -0.10, 0.115), "hand_r": (0.18, -0.34, 0.78), "elbow_r_pole": (-0.24, -0.32, 0.84), "racket_tip_dir": (0.88, -0.18, -0.44), "base_red_normal": (0.20, 0.96, 0.14), "racket_tilt_deg": (0.0, -34.0, 0.0), "hand_l": (0.38, -0.10, 0.90), "elbow_l_pole": (0.48, 0.16, 0.92)})),
        (12, merge_cfg(READY, {"hips_offset": (-0.02, -0.04, -0.13), "hips_rot": (14.0, 10.0, 3.0), "torso_rot": (16.0, 14.0, 4.0), "hand_r": (-0.10, -0.56, 1.04), "elbow_r_pole": (-0.38, -0.30, 0.90), "racket_tip_dir": (0.52, -0.78, 0.34), "base_red_normal": (0.76, 0.62, 0.12), "racket_tilt_deg": (0.0, -40.0, 0.0), "hand_l": (0.34, 0.04, 0.92)})),
        (18, merge_cfg(READY, {"hips_offset": (-0.05, -0.05, -0.11), "hips_rot": (12.0, 18.0, 4.0), "torso_rot": (12.0, 20.0, 4.0), "hand_r": (-0.38, -0.52, 1.22), "elbow_r_pole": (-0.54, -0.16, 0.98), "racket_tip_dir": (0.14, -0.82, 0.55), "base_red_normal": (0.90, 0.38, 0.10), "racket_tilt_deg": (0.0, -30.0, 0.0), "hand_l": (0.32, 0.06, 0.90)})),
        (26, READY),
    ]))
    specs.append(("fh_sidespin_right", 28, [
        (0, READY),
        (7, merge_cfg(READY, {"hips_offset": (-0.09, 0.06, -0.22), "hips_rot": (18.0, 38.0, 8.0), "torso_rot": (20.0, 34.0, 8.0), "foot_r": (-0.36, 0.20, 0.115), "foot_l": (0.30, -0.14, 0.115), "hand_r": (-0.58, -0.04, 0.84), "elbow_r_pole": (-0.64, 0.26, 0.90), "racket_tip_dir": (-0.78, -0.56, 0.26), "base_red_normal": (0.54, -0.82, 0.12), "racket_tilt_deg": (-26.0, 16.0, 10.0), "hand_l": (0.08, -0.44, 0.94)})),
        (14, merge_cfg(READY, {"hips_offset": (0.04, -0.05, -0.14), "hips_rot": (14.0, -14.0, -6.0), "torso_rot": (16.0, -20.0, -6.0), "hand_r": (-0.24, -0.52, 0.96), "elbow_r_pole": (-0.50, -0.12, 0.86), "racket_tip_dir": (-0.60, -0.70, 0.38), "base_red_normal": (0.70, -0.70, 0.10), "racket_tilt_deg": (-30.0, 20.0, 12.0), "hand_l": (0.36, -0.06, 0.94)})),
        (20, merge_cfg(READY, {"hips_offset": (0.07, -0.06, -0.11), "hips_rot": (10.0, -30.0, -8.0), "torso_rot": (12.0, -28.0, -8.0), "hand_r": (0.20, -0.44, 1.18), "elbow_r_pole": (-0.24, -0.26, 0.98), "racket_tip_dir": (-0.24, -0.74, 0.62), "base_red_normal": (0.82, -0.54, 0.10), "racket_tilt_deg": (-22.0, 16.0, 8.0), "hand_l": (0.38, 0.08, 0.90)})),
        (28, READY),
    ]))
    specs.append(("fh_sidespin_left", 28, [
        (0, READY),
        (7, merge_cfg(READY, {"hips_offset": (0.02, 0.04, -0.21), "hips_rot": (18.0, 16.0, 0.0), "torso_rot": (20.0, 14.0, 0.0), "hand_r": (-0.20, -0.22, 0.88), "elbow_r_pole": (-0.46, 0.14, 0.90), "racket_tip_dir": (-0.66, -0.72, 0.20), "base_red_normal": (0.70, -0.70, 0.10), "racket_tilt_deg": (18.0, 14.0, -12.0), "hand_l": (0.28, -0.34, 0.92)})),
        (14, merge_cfg(READY, {"hips_offset": (-0.07, -0.04, -0.15), "hips_rot": (14.0, -4.0, 8.0), "torso_rot": (16.0, -8.0, 8.0), "hand_r": (-0.42, -0.52, 1.00), "elbow_r_pole": (-0.62, -0.02, 0.88), "racket_tip_dir": (-0.74, -0.60, 0.30), "base_red_normal": (0.58, -0.80, 0.10), "racket_tilt_deg": (26.0, 14.0, -14.0), "hand_l": (0.34, -0.12, 0.92)})),
        (20, merge_cfg(READY, {"hips_offset": (-0.08, -0.05, -0.13), "hips_rot": (12.0, -10.0, 10.0), "torso_rot": (12.0, -12.0, 10.0), "hand_r": (-0.56, -0.40, 1.18), "elbow_r_pole": (-0.68, 0.06, 0.96), "racket_tip_dir": (-0.68, -0.58, 0.44), "base_red_normal": (0.56, -0.80, 0.10), "racket_tilt_deg": (18.0, 12.0, -10.0)})),
        (28, READY),
    ]))
    specs.append(("fh_flat_hit", 22, [
        (0, READY),
        (6, merge_cfg(READY, {"hips_offset": (-0.05, 0.05, -0.18), "hips_rot": (16.0, 28.0, 4.0), "torso_rot": (18.0, 24.0, 4.0), "hand_r": (-0.48, -0.08, 0.96), "elbow_r_pole": (-0.58, 0.22, 0.96), "racket_tip_dir": (-0.82, -0.56, 0.08), "base_red_normal": (0.54, -0.84, 0.06), "racket_tilt_deg": (0.0, 4.0, 0.0), "hand_l": (0.14, -0.42, 0.94)})),
        (11, merge_cfg(READY, {"hips_offset": (0.03, -0.06, -0.14), "hips_rot": (14.0, -10.0, -3.0), "torso_rot": (16.0, -14.0, -3.0), "hand_r": (-0.26, -0.56, 1.00), "elbow_r_pole": (-0.52, -0.10, 0.92), "racket_tip_dir": (-0.68, -0.72, 0.08), "base_red_normal": (0.70, -0.70, 0.06), "racket_tilt_deg": (0.0, 6.0, 0.0), "hand_l": (0.34, -0.12, 0.92)})),
        (16, merge_cfg(READY, {"hips_offset": (0.04, -0.06, -0.13), "hips_rot": (12.0, -18.0, -4.0), "torso_rot": (14.0, -20.0, -4.0), "hand_r": (-0.04, -0.50, 1.08), "racket_tip_dir": (-0.48, -0.86, 0.14), "base_red_normal": (0.84, -0.52, 0.06), "racket_tilt_deg": (0.0, 6.0, 0.0)})),
        (22, READY),
    ]))
    specs.append(("fh_smash", 26, [
        (0, READY),
        (7, merge_cfg(READY, {"hips_offset": (-0.09, 0.09, -0.12), "hips_rot": (8.0, 48.0, 8.0), "torso_rot": (6.0, 44.0, 8.0), "head_look": (0.0, -0.88, 0.44), "foot_r": (-0.38, 0.24, 0.115), "foot_l": (0.30, -0.16, 0.115), "hand_r": (-0.54, 0.08, 1.54), "elbow_r_pole": (-0.66, 0.22, 1.32), "racket_tip_dir": (-0.52, -0.32, 0.78), "base_red_normal": (0.32, -0.92, 0.18), "racket_tilt_deg": (0.0, 16.0, 0.0), "hand_l": (0.12, -0.52, 1.44), "elbow_l_pole": (0.34, -0.24, 1.12)})),
        (12, merge_cfg(READY, {"hips_offset": (0.05, -0.09, -0.16), "hips_rot": (18.0, -14.0, -6.0), "torso_rot": (22.0, -22.0, -6.0), "head_look": (0.0, -0.96, 0.18), "foot_r": (-0.36, 0.20, 0.115), "foot_l": (0.30, -0.18, 0.115), "hand_r": (-0.22, -0.60, 1.24), "elbow_r_pole": (-0.56, -0.16, 1.14), "racket_tip_dir": (-0.68, -0.68, 0.26), "base_red_normal": (0.66, -0.74, 0.10), "racket_tilt_deg": (0.0, 24.0, 0.0), "hand_l": (0.40, 0.04, 0.90)})),
        (18, merge_cfg(READY, {"hips_offset": (0.08, -0.12, -0.21), "hips_rot": (22.0, -34.0, -8.0), "torso_rot": (26.0, -30.0, -8.0), "hand_r": (0.18, -0.58, 0.96), "elbow_r_pole": (-0.28, -0.34, 0.98), "racket_tip_dir": (-0.20, -0.88, -0.40), "base_red_normal": (0.86, -0.46, 0.10), "racket_tilt_deg": (0.0, 18.0, 0.0), "hand_l": (0.42, -0.12, 0.92)})),
        (26, READY),
    ]))
    specs.append(("fh_chop_backspin", 30, [
        (0, READY),
        (8, merge_cfg(READY, {"hips_offset": (-0.08, 0.08, -0.14), "hips_rot": (12.0, 40.0, 6.0), "torso_rot": (14.0, 34.0, 6.0), "foot_r": (-0.38, 0.22, 0.115), "foot_l": (0.34, -0.16, 0.115), "hand_r": (-0.52, 0.06, 1.34), "elbow_r_pole": (-0.62, 0.24, 1.12), "racket_tip_dir": (-0.68, -0.46, 0.56), "base_red_normal": (0.46, -0.86, 0.16), "racket_tilt_deg": (0.0, -42.0, 0.0), "hand_l": (0.12, -0.46, 1.06)})),
        (16, merge_cfg(READY, {"hips_offset": (0.03, -0.05, -0.26), "hips_rot": (22.0, 2.0, -2.0), "torso_rot": (24.0, -6.0, -2.0), "foot_r": (-0.38, 0.22, 0.115), "foot_l": (0.34, -0.18, 0.115), "hand_r": (-0.26, -0.56, 0.80), "elbow_r_pole": (-0.52, -0.12, 0.86), "racket_tip_dir": (-0.72, -0.68, -0.12), "base_red_normal": (0.68, -0.72, 0.10), "racket_tilt_deg": (0.0, -48.0, 0.0), "hand_l": (0.40, -0.20, 0.98)})),
        (22, merge_cfg(READY, {"hips_offset": (0.05, -0.06, -0.27), "hips_rot": (22.0, -14.0, -4.0), "torso_rot": (24.0, -16.0, -4.0), "foot_r": (-0.36, 0.20, 0.115), "foot_l": (0.34, -0.18, 0.115), "hand_r": (-0.02, -0.58, 0.72), "elbow_r_pole": (-0.36, -0.24, 0.84), "racket_tip_dir": (-0.42, -0.84, -0.34), "base_red_normal": (0.82, -0.54, 0.10), "racket_tilt_deg": (0.0, -44.0, 0.0), "hand_l": (0.44, -0.22, 0.98)})),
        (30, READY),
    ]))
    specs.append(("bh_chop_backspin", 30, [
        (0, READY),
        (8, merge_cfg(READY, {"hips_offset": (0.07, 0.06, -0.14), "hips_rot": (12.0, -26.0, -6.0), "torso_rot": (16.0, -26.0, -6.0), "foot_l": (0.38, 0.18, 0.115), "foot_r": (-0.34, -0.14, 0.115), "hand_r": (0.18, -0.26, 1.30), "elbow_r_pole": (-0.22, -0.28, 1.08), "racket_tip_dir": (0.64, -0.52, 0.56), "base_red_normal": (0.52, 0.84, 0.12), "racket_tilt_deg": (0.0, 42.0, 0.0), "hand_l": (0.42, -0.10, 1.02)})),
        (16, merge_cfg(READY, {"hips_offset": (-0.03, -0.05, -0.26), "hips_rot": (22.0, 10.0, 3.0), "torso_rot": (24.0, 12.0, 3.0), "foot_l": (0.38, 0.18, 0.115), "foot_r": (-0.34, -0.16, 0.115), "hand_r": (-0.16, -0.58, 0.78), "elbow_r_pole": (-0.44, -0.22, 0.84), "racket_tip_dir": (0.62, -0.76, -0.14), "base_red_normal": (0.76, 0.62, 0.10), "racket_tilt_deg": (0.0, 48.0, 0.0), "hand_l": (0.44, -0.16, 0.96)})),
        (22, merge_cfg(READY, {"hips_offset": (-0.06, -0.06, -0.27), "hips_rot": (22.0, 18.0, 4.0), "torso_rot": (24.0, 20.0, 4.0), "hand_r": (-0.42, -0.54, 0.72), "elbow_r_pole": (-0.58, -0.14, 0.84), "racket_tip_dir": (0.24, -0.90, -0.36), "base_red_normal": (0.88, 0.40, 0.10), "racket_tilt_deg": (0.0, 42.0, 0.0), "hand_l": (0.42, -0.18, 0.96)})),
        (30, READY),
    ]))
    specs.append(("push_short", 22, [
        (0, READY),
        (6, merge_cfg(READY, {"hips_offset": (-0.02, -0.11, -0.21), "hips_rot": (22.0, 8.0, 0.0), "torso_rot": (26.0, 6.0, 0.0), "foot_r": (-0.24, -0.16, 0.115), "foot_l": (0.28, 0.04, 0.115), "hand_r": (-0.22, -0.46, 0.87), "elbow_r_pole": (-0.46, -0.12, 0.86), "racket_tip_dir": (-0.64, -0.76, 0.04), "base_red_normal": (0.76, -0.64, 0.06), "racket_tilt_deg": (0.0, -34.0, 0.0), "hand_l": (0.26, -0.26, 0.92)})),
        (12, merge_cfg(READY, {"hips_offset": (-0.02, -0.15, -0.23), "hips_rot": (24.0, 4.0, 0.0), "torso_rot": (28.0, 4.0, 0.0), "foot_r": (-0.24, -0.22, 0.115), "foot_l": (0.28, 0.06, 0.115), "hand_r": (-0.18, -0.58, 0.84), "elbow_r_pole": (-0.46, -0.22, 0.84), "racket_tip_dir": (-0.62, -0.78, -0.02), "base_red_normal": (0.78, -0.62, 0.06), "racket_tilt_deg": (0.0, -40.0, 0.0), "hand_l": (0.30, -0.18, 0.92)})),
        (22, READY),
    ]))
    specs.append(("push_long", 24, [
        (0, READY),
        (6, merge_cfg(READY, {"hips_offset": (-0.04, -0.06, -0.20), "hips_rot": (20.0, 14.0, 0.0), "torso_rot": (24.0, 12.0, 0.0), "foot_r": (-0.26, -0.08, 0.115), "foot_l": (0.28, 0.06, 0.115), "hand_r": (-0.28, -0.34, 0.92), "elbow_r_pole": (-0.52, 0.02, 0.88), "racket_tip_dir": (-0.70, -0.70, 0.08), "base_red_normal": (0.70, -0.70, 0.06), "racket_tilt_deg": (0.0, -40.0, 0.0)})),
        (13, merge_cfg(READY, {"hips_offset": (0.01, -0.19, -0.24), "hips_rot": (24.0, -8.0, -2.0), "torso_rot": (30.0, -8.0, -2.0), "foot_r": (-0.24, -0.26, 0.115), "foot_l": (0.28, 0.08, 0.115), "hand_r": (-0.14, -0.70, 0.80), "elbow_r_pole": (-0.46, -0.30, 0.82), "racket_tip_dir": (-0.60, -0.78, -0.10), "base_red_normal": (0.78, -0.60, 0.06), "racket_tilt_deg": (0.0, -46.0, 0.0), "hand_l": (0.34, -0.08, 0.92)})),
        (24, READY),
    ]))
    specs.append(("fh_push", 24, [
        (0, READY),
        (6, merge_cfg(READY, {"hips_offset": (-0.08, -0.08, -0.20), "hips_rot": (20.0, 18.0, 4.0), "torso_rot": (24.0, 16.0, 3.0), "head_look": (-0.12, -0.98, -0.16), "foot_r": (-0.34, -0.18, 0.115), "foot_l": (0.28, 0.06, 0.115), "knee_r_pole": (-0.44, -0.66, 0.44), "knee_l_pole": (0.36, -0.58, 0.45), "hand_r": (-0.42, -0.32, 0.94), "elbow_r_pole": (-0.58, 0.06, 0.90), "racket_tip_dir": (-0.72, -0.68, 0.14), "base_red_normal": (0.68, -0.72, 0.08), "racket_tilt_deg": (0.0, -34.0, 0.0), "hand_l": (0.28, -0.24, 0.92), "elbow_l_pole": (0.46, 0.14, 0.90)})),
        (13, merge_cfg(READY, {"hips_offset": (-0.06, -0.17, -0.24), "hips_rot": (24.0, 6.0, 2.0), "torso_rot": (28.0, 4.0, 2.0), "head_look": (-0.10, -0.97, -0.20), "foot_r": (-0.36, -0.24, 0.115), "foot_l": (0.28, 0.08, 0.115), "knee_r_pole": (-0.46, -0.72, 0.42), "knee_l_pole": (0.36, -0.56, 0.44), "hand_r": (-0.32, -0.62, 0.83), "elbow_r_pole": (-0.56, -0.22, 0.84), "racket_tip_dir": (-0.66, -0.74, -0.06), "base_red_normal": (0.74, -0.66, 0.08), "racket_tilt_deg": (0.0, -40.0, 0.0), "hand_l": (0.34, -0.14, 0.90), "elbow_l_pole": (0.48, 0.16, 0.90)})),
        (17, merge_cfg(READY, {"hips_offset": (-0.04, -0.15, -0.22), "hips_rot": (22.0, 2.0, 0.0), "torso_rot": (26.0, 0.0, 0.0), "head_look": (-0.06, -0.98, -0.18), "foot_r": (-0.34, -0.20, 0.115), "foot_l": (0.28, 0.06, 0.115), "hand_r": (-0.24, -0.64, 0.80), "elbow_r_pole": (-0.50, -0.26, 0.83), "racket_tip_dir": (-0.58, -0.80, -0.12), "base_red_normal": (0.80, -0.58, 0.08), "racket_tilt_deg": (0.0, -38.0, 0.0), "hand_l": (0.32, -0.16, 0.90), "elbow_l_pole": (0.46, 0.14, 0.90)})),
        (24, READY),
    ]))
    specs.append(("bh_push", 24, [
        (0, READY),
        (6, merge_cfg(READY, {"hips_offset": (0.05, -0.07, -0.21), "hips_rot": (20.0, -4.0, -2.0), "torso_rot": (22.0, -4.0, -2.0), "head_look": (0.08, -0.98, -0.16), "foot_l": (0.32, -0.20, 0.115), "foot_r": (-0.28, 0.04, 0.115), "knee_l_pole": (0.40, -0.72, 0.44), "knee_r_pole": (-0.36, -0.56, 0.45), "hand_r": (0.06, -0.34, 0.94), "elbow_r_pole": (-0.24, -0.24, 0.72), "racket_tip_dir": (0.76, -0.64, 0.10), "base_red_normal": (0.64, 0.76, 0.08), "racket_tilt_deg": (0.0, 34.0, 0.0), "hand_l": (0.40, -0.14, 0.90), "elbow_l_pole": (0.50, 0.16, 0.90)})),
        (13, merge_cfg(READY, {"hips_offset": (0.06, -0.14, -0.23), "hips_rot": (22.0, -2.0, -2.0), "torso_rot": (24.0, -2.0, -2.0), "head_look": (0.10, -0.97, -0.20), "foot_l": (0.32, -0.22, 0.115), "foot_r": (-0.28, 0.06, 0.115), "knee_l_pole": (0.40, -0.74, 0.43), "knee_r_pole": (-0.36, -0.54, 0.44), "hand_r": (0.14, -0.52, 0.85), "elbow_r_pole": (-0.22, -0.30, 0.70), "racket_tip_dir": (0.68, -0.72, -0.06), "base_red_normal": (0.72, 0.68, 0.08), "racket_tilt_deg": (0.0, 40.0, 0.0), "hand_l": (0.44, -0.04, 0.90), "elbow_l_pole": (0.52, 0.18, 0.90)})),
        (17, merge_cfg(READY, {"hips_offset": (0.05, -0.13, -0.22), "hips_rot": (20.0, 0.0, -1.0), "torso_rot": (22.0, 0.0, -1.0), "head_look": (0.08, -0.98, -0.18), "foot_l": (0.32, -0.20, 0.115), "foot_r": (-0.28, 0.06, 0.115), "hand_r": (0.18, -0.56, 0.82), "elbow_r_pole": (-0.18, -0.34, 0.70), "racket_tip_dir": (0.58, -0.80, -0.12), "base_red_normal": (0.80, 0.58, 0.08), "racket_tilt_deg": (0.0, 38.0, 0.0), "hand_l": (0.42, -0.08, 0.90), "elbow_l_pole": (0.50, 0.16, 0.90)})),
        (24, READY),
    ]))
    specs.append(("serve_toss_stroke", 38, [
        (0, merge_cfg(READY, {"hips_offset": (-0.02, 0.04, -0.20), "hips_rot": (16.0, 52.0, 0.0), "torso_rot": (20.0, 36.0, 0.0), "foot_r": (-0.34, 0.22, 0.115), "foot_l": (0.32, -0.16, 0.115), "hand_l": (0.04, -0.46, 0.90), "elbow_l_pole": (0.36, -0.12, 0.88), "hand_l_dir": (0.0, -1.0, 0.0), "hand_l_palm": (0.0, 0.0, 1.0), "finger_curl_l": 4.0, "hand_r": (-0.44, -0.14, 0.92), "elbow_r_pole": (-0.58, 0.18, 0.92), "racket_tip_dir": (-0.60, -0.78, -0.12), "base_red_normal": (0.78, -0.60, 0.08), "racket_tilt_deg": (16.0, -30.0, 0.0)})),
        (11, merge_cfg(READY, {"hips_offset": (-0.04, 0.04, -0.11), "hips_rot": (10.0, 56.0, 0.0), "torso_rot": (12.0, 38.0, 0.0), "head_look": (0.0, -0.82, 0.56), "foot_r": (-0.34, 0.22, 0.115), "foot_l": (0.32, -0.16, 0.115), "hand_l": (0.04, -0.48, 1.44), "elbow_l_pole": (0.34, -0.22, 1.08), "hand_l_dir": (0.0, -0.8, 0.6), "hand_l_palm": (0.0, 0.0, 1.0), "finger_curl_l": 2.0, "hand_r": (-0.54, 0.06, 1.18), "elbow_r_pole": (-0.66, 0.28, 1.02), "racket_tip_dir": (-0.58, -0.45, 0.68), "base_red_normal": (0.45, -0.86, 0.14), "racket_tilt_deg": (20.0, -34.0, 0.0)})),
        (20, merge_cfg(READY, {"hips_offset": (0.02, -0.04, -0.24), "hips_rot": (18.0, 14.0, 0.0), "torso_rot": (22.0, 6.0, 0.0), "head_look": (0.0, -0.96, -0.18), "foot_r": (-0.34, 0.18, 0.115), "foot_l": (0.32, -0.14, 0.115), "hand_l": (0.34, -0.06, 0.92), "hand_r": (-0.16, -0.52, 0.86), "elbow_r_pole": (-0.46, -0.10, 0.86), "racket_tip_dir": (-0.42, -0.78, -0.46), "base_red_normal": (0.78, -0.48, 0.10), "racket_tilt_deg": (28.0, -34.0, 0.0)})),
        (28, merge_cfg(READY, {"hips_offset": (0.02, -0.02, -0.18), "hips_rot": (16.0, 2.0, 0.0), "torso_rot": (18.0, -4.0, 0.0), "hand_l": (0.28, -0.28, 0.94), "hand_r": (0.04, -0.48, 1.08), "elbow_r_pole": (-0.34, -0.20, 0.92), "racket_tip_dir": (-0.18, -0.84, 0.50), "base_red_normal": (0.86, -0.34, 0.08), "racket_tilt_deg": (12.0, -10.0, 0.0)})),
        (38, READY),
    ]))
    specs.append(("off_balance_stumble", 30, [
        (0, READY),
        (6, merge_cfg(READY, {"hips_offset": (-0.10, 0.14, -0.16), "hips_rot": (-10.0, 18.0, 18.0), "torso_rot": (-14.0, 14.0, 16.0), "head_look": (-0.15, -0.96, 0.20), "foot_r": (-0.36, 0.24, 0.115), "foot_l": (0.28, -0.12, 0.22), "knee_r_pole": (-0.42, -0.40, 0.46), "knee_l_pole": (0.34, -0.48, 0.50), "hand_r": (-0.48, -0.22, 1.24), "elbow_r_pole": (-0.64, 0.18, 0.96), "racket_tip_dir": (-0.66, -0.50, 0.56), "base_red_normal": (0.50, -0.66, 0.16), "racket_tilt_deg": (0.0, -44.0, 0.0), "hand_l": (0.56, -0.08, 1.32), "elbow_l_pole": (0.58, 0.24, 1.04)})),
        (12, merge_cfg(READY, {"hips_offset": (-0.14, 0.20, -0.22), "hips_rot": (-14.0, 22.0, 22.0), "torso_rot": (-16.0, 16.0, 18.0), "head_look": (-0.18, -0.94, 0.26), "foot_r": (-0.42, 0.34, 0.115), "foot_l": (0.24, -0.06, 0.20), "knee_r_pole": (-0.46, -0.34, 0.44), "knee_l_pole": (0.32, -0.46, 0.48), "hand_r": (-0.54, -0.14, 1.30), "elbow_r_pole": (-0.68, 0.24, 1.00), "racket_tip_dir": (-0.62, -0.44, 0.65), "base_red_normal": (0.44, -0.62, 0.20), "racket_tilt_deg": (0.0, -48.0, 0.0), "hand_l": (0.62, 0.02, 1.36), "elbow_l_pole": (0.62, 0.30, 1.06)})),
        (20, merge_cfg(READY, {"hips_offset": (-0.06, 0.12, -0.25), "hips_rot": (8.0, 14.0, 8.0), "torso_rot": (12.0, 10.0, 6.0), "foot_r": (-0.40, 0.30, 0.115), "foot_l": (0.28, -0.10, 0.115), "hand_r": (-0.36, -0.34, 0.98), "elbow_r_pole": (-0.50, 0.08, 0.90), "racket_tip_dir": (-0.48, -0.84, 0.24), "base_red_normal": (0.84, -0.48, 0.08), "racket_tilt_deg": (0.0, -16.0, 0.0), "hand_l": (0.32, -0.30, 1.00)})),
        (30, READY),
    ]))
    return specs


def bake_all_actions(arm_obj):
    bpy.ops.object.select_all(action="DESELECT")
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="POSE")

    if arm_obj.animation_data is None:
        arm_obj.animation_data_create()

    created_actions = []
    for name, frame_end, keyframes in build_baseline_specs():
        action = bpy.data.actions.new(name=name)
        action.use_fake_user = True
        arm_obj.animation_data.action = action

        for frame in range(0, frame_end + 1):
            bpy.context.scene.frame_set(frame)
            cfg = interpolate_cfg_at_frame(keyframes, frame)
            apply_athletic_pose(arm_obj, cfg)
            for pb in arm_obj.pose.bones:
                pb.keyframe_insert(data_path="rotation_quaternion", frame=frame)
                if pb.name == "Hips":
                    pb.keyframe_insert(data_path="location", frame=frame)

        track = arm_obj.animation_data.nla_tracks.new()
        track.name = name
        strip = track.strips.new(name=name, start=0, action=action)
        strip.action_frame_start = 0
        strip.action_frame_end = frame_end
        track.mute = True
        created_actions.append(name)

    # Retarget any MediaPipe .pose.json clips in MOCAP_DIR (overriding matching action names or adding new ones).
    retargeted = []
    if MOCAP_DIR and os.path.isdir(MOCAP_DIR):
        for json_path in sorted(glob.glob(os.path.join(MOCAP_DIR, "*.pose.json"))):
            act = retarget_mocap_clip(arm_obj, json_path)
            if act:
                retargeted.append(act)
                if act not in created_actions:
                    created_actions.append(act)

    arm_obj.animation_data.action = bpy.data.actions["idle_ready"]
    bpy.context.scene.frame_set(0)
    bpy.ops.object.mode_set(mode="OBJECT")
    print(f"BAKED ACTIONS ({len(created_actions)}, mocap_retargeted={len(retargeted)}): {', '.join(created_actions)}")
    return created_actions


def export_assets(arm_obj):
    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    os.makedirs(os.path.dirname(OUT_BLEND), exist_ok=True)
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


def render_shakehand_previews(arm_obj):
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
    fill_data.energy = 160.0
    fill_data.size = 2.5
    fill = bpy.data.objects.new("FillLight", fill_data)
    fill.location = (1.5, -2.5, 1.8)
    fill.rotation_euler = (vec((0, 0, 1.0)) - fill.location).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(fill)

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 65.0
    cam = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam

    for track in arm_obj.animation_data.nla_tracks:
        track.mute = True

    arm_obj.animation_data.action = bpy.data.actions["idle_ready"]
    scene.frame_set(0)
    bpy.context.view_layer.update()

    pb_grip = arm_obj.pose.bones["RacketGrip"]
    g = arm_obj.matrix_world @ pb_grip.head
    g_mat = (arm_obj.matrix_world.to_3x3() @ pb_grip.matrix.to_3x3())
    gx = g_mat.col[0].normalized()
    gy = g_mat.col[1].normalized()
    gz = g_mat.col[2].normalized()
    target_pt = g + gy * 0.06
    grip_views = [
        ("grip_01_forehand_red", target_pt + gz * 0.34 + gx * 0.10 - gy * 0.06, target_pt),
        ("grip_02_backhand_black", target_pt - gz * 0.34 + gx * 0.10 - gy * 0.06, target_pt),
        ("grip_03_palm_fingers", target_pt - gx * 0.30 + gz * 0.14 - gy * 0.08, g + gy * 0.03),
        ("grip_04_top_forearm", target_pt + gx * 0.38 - gy * 0.06, target_pt),
    ]
    for tag, cloc, target in grip_views:
        cam.location = cloc
        cam.rotation_euler = (target - cloc).to_track_quat("-Z", "Y").to_euler()
        out_png = os.path.join(PREVIEW_DIR, f"{tag}.png")
        scene.render.filepath = out_png
        bpy.ops.render.render(write_still=True)
        print(f"PREVIEW SAVED: {out_png}")

    # Full-body ready view
    cam_data.lens = 50.0
    cam.location = vec((-0.35, -2.75, 1.15))
    cam.rotation_euler = (vec((0.0, 0.0, 0.90)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    out_png = os.path.join(PREVIEW_DIR, "grip_05_fullbody_ready.png")
    scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)
    print(f"PREVIEW SAVED: {out_png}")

    if RENDER_ACTION:
        scene.render.resolution_x = 512
        scene.render.resolution_y = 512
        cam_data.lens = 45.0
        for act_name in [a.strip() for a in RENDER_ACTION.split(",") if a.strip()]:
            if act_name not in bpy.data.actions:
                continue
            act = bpy.data.actions[act_name]
            arm_obj.animation_data.action = act
            f_end = int(round(act.frame_range[1]))
            sample_frames = [int(round(f_end * k / 7.0)) for k in range(8)]
            views = [
                ("front", vec((0.0, -3.1, 1.15)), vec((0.0, 0.0, 0.92))),
                ("back", vec((0.0, 3.1, 1.15)), vec((0.0, 0.0, 0.92))),
                ("top", vec((0.0, -0.02, 2.75)), vec((0.0, 0.0, 0.90))),
            ]
            for vname, cloc, target in views:
                cam.location = cloc
                cam.rotation_euler = (target - cloc).to_track_quat("-Z", "Y").to_euler()
                for idx_k, fr in enumerate(sample_frames):
                    scene.frame_set(fr)
                    bpy.context.view_layer.update()
                    out_png = os.path.join(PREVIEW_DIR, f"{act_name}_{vname}_{idx_k:02d}_f{fr:02d}.png")
                    scene.render.filepath = out_png
                    bpy.ops.render.render(write_still=True)
            print(f"ACTION 3-VIEW RENDERS SAVED: {act_name} ({len(sample_frames)} frames x 3 views)")


def main():
    clear_scene()
    human = import_and_clean_human()
    racket = import_and_normalize_racket()
    arm_obj = build_armature()
    skin_human_to_armature(human, arm_obj)
    attach_racket_to_rig(racket, arm_obj)
    bake_all_actions(arm_obj)
    export_assets(arm_obj)
    render_shakehand_previews(arm_obj)


if __name__ == "__main__":
    main()
