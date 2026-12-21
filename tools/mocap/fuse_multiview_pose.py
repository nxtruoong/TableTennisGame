import argparse
import json
from pathlib import Path

import numpy as np
from scipy.interpolate import CubicSpline
from scipy.signal import savgol_filter


def mp_to_blender_array(data):
    yaw_rad = np.radians(float(data.get("camera_yaw_deg", 0.0)))
    mirror_x = bool(data.get("mirror_x", False))
    c, s = np.cos(yaw_rad), np.sin(yaw_rad)
    rot_z = np.array([[c, -s, 0.0], [s, c, 0.0], [0.0, 0.0, 1.0]], dtype=np.float64)

    names = list(data["frames"][0]["landmarks_mp"].keys())
    n_frames = len(data["frames"])
    pos3d = np.zeros((n_frames, len(names), 3), dtype=np.float64)
    pos2d = np.full((n_frames, len(names), 2), np.nan, dtype=np.float64)
    vis = np.zeros((n_frames, len(names)), dtype=np.float64)

    for i, fr in enumerate(data["frames"]):
        lms = fr["landmarks_mp"]
        l2 = fr.get("landmarks_2d")
        vs = fr["visibility"]
        for j, name in enumerate(names):
            lm = lms[name]
            x = -lm[0] if mirror_x else lm[0]
            y = lm[2]
            z = -lm[1]
            pos3d[i, j] = rot_z @ np.array([x, y, z], dtype=np.float64)
            vis[i, j] = float(vs[name])
            if l2 and name in l2:
                pos2d[i, j] = l2[name]
    return names, pos3d, pos2d, vis


def normalize_2d_to_metric_xz(names, pos2d, yaw_deg, mirror_x=False):
    if not np.isfinite(pos2d[:, 0, 0]).any():
        return None
    idx = {n: i for i, n in enumerate(names)}
    head_v = pos2d[:, idx["nose"], 1]
    ank_v = np.maximum(pos2d[:, idx["left_ankle"], 1], pos2d[:, idx["right_ankle"], 1])
    span_px = float(np.nanpercentile(ank_v - head_v, 90))
    # Athletic crouched ready stance nose-to-ankle vertical height is ~1.38 m on a 1.85 m humanoid.
    px_per_m = span_px / 1.38
    floor_v = float(np.nanmedian(np.maximum(pos2d[:, idx["left_heel"], 1], pos2d[:, idx["right_heel"], 1])))
    mid_u = float(np.nanmedian(0.5 * (pos2d[:, idx["left_ankle"], 0] + pos2d[:, idx["right_ankle"], 0])))

    is_back = abs(((yaw_deg + 180.0) % 360.0) - 180.0) > 90.0
    sign_x = -1.0 if (is_back ^ mirror_x) else 1.0

    xz = np.zeros_like(pos2d)
    xz[:, :, 0] = sign_x * (pos2d[:, :, 0] - mid_u) / px_per_m
    xz[:, :, 1] = (floor_v - pos2d[:, :, 1]) / px_per_m
    return xz


def build_valid_frame_mask(names, pos3d, xz2d=None):
    idx = {n: i for i, n in enumerate(names)}
    if xz2d is not None:
        sh_dx = xz2d[:, idx["left_shoulder"], 0] - xz2d[:, idx["right_shoulder"], 0]
        hip_dx = xz2d[:, idx["left_hip"], 0] - xz2d[:, idx["right_hip"], 0]
        valid = np.isfinite(sh_dx) & (sh_dx > 0.08) & (hip_dx > 0.04)
        rw = xz2d[:, idx["right_wrist"]]
        rw_vel = np.linalg.norm(np.diff(rw, axis=0, prepend=rw[:1]), axis=1)
        valid &= np.isfinite(rw_vel) & (rw_vel < 0.28)
    else:
        sh_dx = pos3d[:, idx["left_shoulder"], 0] - pos3d[:, idx["right_shoulder"], 0]
        hip_dx = pos3d[:, idx["left_hip"], 0] - pos3d[:, idx["right_hip"], 0]
        valid = (sh_dx > 0.06) & (hip_dx > 0.03)
        rw = pos3d[:, idx["right_wrist"]]
        rw_vel = np.linalg.norm(np.diff(rw, axis=0, prepend=rw[:1]), axis=1)
        valid &= rw_vel < 0.22

    bad = ~valid
    bad_dil = bad.copy()
    for shift in (-1, 1):
        bad_dil |= np.roll(bad, shift)
    bad_dil[0] = bad[0]
    bad_dil[-1] = bad[-1]
    return ~bad_dil


def find_phase_offset_2d(names, f_xz, f_vis, f_val, b_xz, b_vis, b_val, period):
    idx = {n: i for i, n in enumerate(names)}
    joints = np.array([idx[k] for k in [
        "left_shoulder", "right_shoulder", "right_elbow", "right_wrist",
        "left_hip", "right_hip", "left_knee", "right_knee", "left_ankle", "right_ankle",
    ]])
    nf, nb = len(f_xz), len(b_xz)
    best_err, best_lag = 1e9, 0

    for lag in range(-period // 2, period // 2 + 1):
        errs = []
        for fi in range(nf):
            bi = fi + lag
            if bi < 0 or bi >= nb or not (f_val[fi] and b_val[bi]):
                continue
            m = (f_vis[fi, joints] > 0.45) & (b_vis[bi, joints] > 0.45)
            if m.sum() >= 6:
                d = np.linalg.norm(f_xz[fi, joints[m]] - b_xz[bi, joints[m]], axis=1)
                errs.append(float(np.mean(d)))
        if len(errs) >= 80:
            med = float(np.median(errs))
            if med < best_err:
                best_err = med
                best_lag = lag
    return best_lag, best_err


def build_periodic_cycle(arr, vis, valid, start_idx, period):
    n_frames = len(arr)
    cyc_arr = np.zeros((period,) + arr.shape[1:], dtype=np.float64)
    cyc_vis = np.zeros((period, vis.shape[1]), dtype=np.float64)
    cyc_val = np.zeros((period,), dtype=bool)

    for p in range(period):
        matches = []
        for k in (-2, -1, 0, 1, 2):
            idx = start_idx + p + k * period
            if 0 <= idx < n_frames and valid[idx]:
                matches.append(idx)
        if matches:
            cyc_arr[p] = np.mean(arr[matches], axis=0)
            cyc_vis[p] = np.mean(vis[matches], axis=0)
            cyc_val[p] = True
    return cyc_arr, cyc_vis, cyc_val


def interpolate_cyclic(arr, mask):
    period, n_joints, dims = arr.shape
    filled = arr.copy()
    t_all = np.arange(period, dtype=np.float64)
    for j in range(n_joints):
        good = np.where(mask[:, j])[0]
        if len(good) == 0 or len(good) == period:
            continue
        t_ext = np.concatenate([good - period, good, good + period]).astype(np.float64)
        for ax in range(dims):
            v_ext = np.concatenate([arr[good, j, ax], arr[good, j, ax], arr[good, j, ax]])
            filled[:, j, ax] = np.interp(t_all, t_ext, v_ext)
    return filled


def smooth_periodic(arr, win=13, poly=3):
    period = len(arr)
    w = min(win, period if period % 2 == 1 else period - 1)
    if w < poly + 2:
        return arr
    tiled = np.concatenate([arr, arr, arr], axis=0)
    return savgol_filter(tiled, window_length=w, polyorder=poly, axis=0)[period : 2 * period]


def reconstruct_3d_with_pythagorean_depth(names, xz_world, y_hint, forward_lean_base, foot_stagger_y):
    # Reconstruct full 3D world coordinates where (X, Z) stays faithful to exact fused 2D pixels,
    # and Y depth recovers true foreshortening (torso forward lean, shoulder coil, hip rotation,
    # staggered foot stance, and limb depth) guided by multi-view Y sign hints.
    idx = {n: i for i, n in enumerate(names)}
    period, n_joints, _ = xz_world.shape
    pos = np.zeros((period, n_joints, 3), dtype=np.float64)
    pos[:, :, 0] = xz_world[:, :, 0]
    pos[:, :, 2] = xz_world[:, :, 1]
    pos[:, :, 1] = y_hint

    l_hip, r_hip = idx["left_hip"], idx["right_hip"]
    l_sh, r_sh = idx["left_shoulder"], idx["right_shoulder"]
    l_kn, r_kn = idx["left_knee"], idx["right_knee"]
    l_an, r_an = idx["left_ankle"], idx["right_ankle"]
    l_hl, r_hl = idx["left_heel"], idx["right_heel"]
    l_fi, r_fi = idx["left_foot_index"], idx["right_foot_index"]
    l_el, r_el = idx["left_elbow"], idx["right_elbow"]
    l_wr, r_wr = idx["left_wrist"], idx["right_wrist"]
    nose = idx["nose"]

    # 1. Grounded foot stagger matching the back & top-down views (left foot forward -Y, right foot back +Y).
    y_l_foot = -0.5 * foot_stagger_y
    y_r_foot = +0.5 * foot_stagger_y
    pos[:, l_an, 1] = y_l_foot
    pos[:, r_an, 1] = y_r_foot
    pos[:, l_hl, 1] = y_l_foot + 0.05
    pos[:, r_hl, 1] = y_r_foot + 0.05
    pos[:, l_fi, 1] = y_l_foot - 0.14
    pos[:, r_fi, 1] = y_r_foot - 0.14

    # 2. Hips Y center & hip yaw from multi-view hint, with hips sitting slightly behind ankle-knee line.
    hip_mid_y = np.zeros(period)
    hip_w_2d = np.abs(pos[:, l_hip, 0] - pos[:, r_hip, 0])
    hip_w_ref = float(np.percentile(hip_w_2d, 95))
    hip_yaw_sign = np.sign(y_hint[:, r_hip] - y_hint[:, l_hip])
    hip_yaw_dy = np.sqrt(np.maximum(0.0, (hip_w_ref * 1.02) ** 2 - hip_w_2d ** 2))
    # Smoothly scale hip yaw depth with hint magnitude so square frames have near-zero yaw.
    raw_hip_dy = y_hint[:, r_hip] - y_hint[:, l_hip]
    hip_dy = 0.5 * raw_hip_dy + 0.5 * np.tanh(raw_hip_dy * 10.0) * hip_yaw_dy
    hip_dy = np.clip(hip_dy, -0.16, 0.16)
    pos[:, r_hip, 1] = hip_mid_y + 0.5 * hip_dy
    pos[:, l_hip, 1] = hip_mid_y - 0.5 * hip_dy

    # 3. Knees sit cleanly forward (-Y) of the hip-ankle chord according to leg crouch depth.
    for kn, hp, an in [(r_kn, r_hip, r_an), (l_kn, l_hip, l_an)]:
        chord_y = 0.5 * (pos[:, hp, 1] + pos[:, an, 1])
        leg_drop = np.clip(0.84 - (pos[:, hp, 2] - pos[:, an, 2]), 0.02, 0.28)
        knee_fwd = np.sqrt(np.maximum(0.01, leg_drop * 0.42))
        pos[:, kn, 1] = chord_y - knee_fwd

    # 4. Torso forward lean + shoulder coil via Pythagorean foreshortening.
    #    Torso pitches forward deepest during coil/backswing (~32 deg) and rises smoothly on follow-through (~18 deg).
    hip_mid_xz = 0.5 * (xz_world[:, l_hip] + xz_world[:, r_hip])
    sh_mid_xz = 0.5 * (xz_world[:, l_sh] + xz_world[:, r_sh])
    torso_2d_len = np.linalg.norm(sh_mid_xz - hip_mid_xz, axis=1)
    torso_ref = max(float(np.percentile(torso_2d_len, 98)) * 1.07, 0.62)
    torso_lean_pyth = np.sqrt(np.maximum(0.0, torso_ref ** 2 - torso_2d_len ** 2))
    # Modulate baseline lean with actual vertical torso drop so follow-through lifts upright like F5/B5.
    drop_frac = np.clip((np.percentile(torso_2d_len, 95) - torso_2d_len) / 0.14, 0.0, 1.0)
    lean_floor = forward_lean_base * (0.72 + 0.45 * drop_frac)
    torso_lean_y = -np.clip(np.maximum(lean_floor, torso_lean_pyth), 0.14, 0.34)

    sh_w_2d = np.abs(pos[:, l_sh, 0] - pos[:, r_sh, 0])
    sh_w_ref = max(float(np.percentile(sh_w_2d, 96)) * 1.02, 0.38)
    sh_dy_pyth = np.sqrt(np.maximum(0.0, sh_w_ref ** 2 - sh_w_2d ** 2))
    raw_sh_dy = y_hint[:, r_sh] - y_hint[:, l_sh]
    # Use smooth sign from multi-view shoulder depth (positive = right shoulder back during forehand backswing!).
    sh_dy = np.tanh(raw_sh_dy * 12.0) * np.maximum(np.abs(raw_sh_dy), 0.85 * sh_dy_pyth)
    sh_dy = np.clip(sh_dy, -0.34, 0.34)

    sh_mid_y = hip_mid_y + torso_lean_y
    pos[:, r_sh, 1] = sh_mid_y + 0.5 * sh_dy
    pos[:, l_sh, 1] = sh_mid_y - 0.5 * sh_dy
    pos[:, nose, 1] = sh_mid_y - 0.08

    # 5. Arms: preserve exact 2D (X, Z) while calibrating Y depth relative to reconstructed shoulders.
    #    Keep full unobstructed back-camera depth (+Y) during backswing, and blend lean offset only in front (-Y).
    for sh, el, wr, is_right in [(r_sh, r_el, r_wr, True), (l_sh, l_el, l_wr, False)]:
        front_blend_el = np.clip(-y_hint[:, el] / 0.18, 0.0, 1.0)
        front_blend_wr = np.clip(-y_hint[:, wr] / 0.18, 0.0, 1.0)
        el_target_y = y_hint[:, el] + 0.30 * torso_lean_y * front_blend_el
        wr_target_y = y_hint[:, wr] + 0.30 * torso_lean_y * front_blend_wr

        ua_2d = np.linalg.norm(xz_world[:, el] - xz_world[:, sh], axis=1)
        fa_2d = np.linalg.norm(xz_world[:, wr] - xz_world[:, el], axis=1)
        ua_len = max(float(np.percentile(ua_2d, 96)) * 1.02, 0.30)
        fa_len = max(float(np.percentile(fa_2d, 96)) * 1.02, 0.27)

        ua_dy_max = np.sqrt(np.maximum(0.0, ua_len ** 2 - ua_2d ** 2))
        fa_dy_max = np.sqrt(np.maximum(0.0, fa_len ** 2 - fa_2d ** 2))

        ua_dy = np.clip(el_target_y - pos[:, sh, 1], -ua_dy_max, ua_dy_max)
        pos[:, el, 1] = pos[:, sh, 1] + ua_dy

        fa_dy = np.clip(wr_target_y - pos[:, el, 1], -fa_dy_max, fa_dy_max)
        if not is_right:
            ua_dy = np.clip(ua_dy, -ua_dy_max, 0.04)
            pos[:, el, 1] = pos[:, sh, 1] + ua_dy
            fa_dy = np.clip(wr_target_y - pos[:, el, 1], -fa_dy_max, -0.04)

        pos[:, wr, 1] = pos[:, el, 1] + fa_dy

    # Enforce anatomical front-of-face clearance during high follow-through salute & recovery so the hand
    # never clips behind the forehead when the back camera briefly occludes it.
    high_center = (pos[:, r_wr, 2] > pos[:, r_sh, 2] - 0.05) & (pos[:, r_wr, 0] > -0.28)
    min_front_y = pos[:, nose, 1] - 0.16
    pos[high_center, r_wr, 1] = np.minimum(pos[high_center, r_wr, 1], min_front_y[high_center])
    pos[high_center, r_el, 1] = np.minimum(pos[high_center, r_el, 1], pos[high_center, r_sh, 1] - 0.14)

    # Re-center around hip midpoint so output conforms cleanly to MediaPipe world schema (origin at hips).
    hip_mid = 0.5 * (pos[:, l_hip] + pos[:, r_hip])
    return pos - hip_mid[:, None, :]


def fuse_front_and_back(names, front_data, back_data, period, forward_lean_base, foot_stagger_y):
    _, f_pos3d, f_pos2d, f_vis = mp_to_blender_array(front_data)
    _, b_pos3d, b_pos2d, b_vis = mp_to_blender_array(back_data)

    f_xz = normalize_2d_to_metric_xz(names, f_pos2d, float(front_data.get("camera_yaw_deg", 0.0)), bool(front_data.get("mirror_x", False)))
    b_xz = normalize_2d_to_metric_xz(names, b_pos2d, float(back_data.get("camera_yaw_deg", 0.0)), bool(back_data.get("mirror_x", False)))
    use_2d = (f_xz is not None) and (b_xz is not None)

    f_val = build_valid_frame_mask(names, f_pos3d, f_xz if use_2d else None)
    b_val = build_valid_frame_mask(names, b_pos3d, b_xz if use_2d else None)

    if use_2d:
        lag, med_err = find_phase_offset_2d(names, f_xz, f_vis, f_val, b_xz, b_vis, b_val, period)
        print(
            f"MULTIVIEW 2D-EXACT ALIGNMENT: lag(back-front)={lag} frames, median_2d_err={med_err*100:.2f} cm, "
            f"valid_front={int(f_val.sum())}/{len(f_val)}, valid_back={int(b_val.sum())}/{len(b_val)}"
        )
    else:
        lag, med_err = 0, 0.0

    f_cyc_3d, f_cyc_vis, f_cyc_val = build_periodic_cycle(f_pos3d, f_vis, f_val, 0, period)
    b_cyc_3d, b_cyc_vis, b_cyc_val = build_periodic_cycle(b_pos3d, b_vis, b_val, lag, period)

    f_mask = f_cyc_val[:, None] & (f_cyc_vis >= 0.25)
    b_mask = b_cyc_val[:, None] & (b_cyc_vis >= 0.25)
    f_3d_fill = interpolate_cyclic(f_cyc_3d, f_mask)
    b_3d_fill = interpolate_cyclic(b_cyc_3d, b_mask)

    idx = {n: i for i, n in enumerate(names)}
    right_arm_ids = {idx["right_elbow"], idx["right_wrist"], idx["right_pinky"], idx["right_index"], idx["right_thumb"]}
    left_arm_ids = {idx["left_elbow"], idx["left_wrist"], idx["left_pinky"], idx["left_index"], idx["left_thumb"]}
    f_counts = f_mask.sum(axis=0)
    b_counts = b_mask.sum(axis=0)

    # Fuse multi-view Y depth hint (back camera authoritative behind hips, front camera authoritative in front).
    y_hint = np.zeros((period, len(names)), dtype=np.float64)
    fused_vis = np.zeros((period, len(names)), dtype=np.float64)
    for p in range(period):
        for j in range(len(names)):
            wf = (f_cyc_vis[p, j] ** 2) if f_mask[p, j] else 0.0
            wb = (b_cyc_vis[p, j] ** 2) if b_mask[p, j] else 0.0
            if j in left_arm_ids:
                wb *= 0.05
            if wf + wb < 1e-6:
                y_hint[p, j] = f_3d_fill[p, j, 1] if f_counts[j] >= b_counts[j] else b_3d_fill[p, j, 1]
                fused_vis[p, j] = 0.65
                continue
            yf, yb = f_3d_fill[p, j, 1], b_3d_fill[p, j, 1]
            wy_f, wy_b = wf, wb
            if j in right_arm_ids:
                if b_mask[p, j] and b_cyc_vis[p, j] >= 0.55 and yb > 0.02:
                    wy_b *= 8.0
                    wy_f *= 0.15
                elif f_mask[p, j] and f_cyc_vis[p, j] >= 0.35 and yf < -0.12:
                    wy_f *= 8.0
                    wy_b *= 0.15
            elif j in (idx["left_shoulder"], idx["right_shoulder"]):
                if f_mask[p, j]:
                    wy_f *= 2.0
            y_hint[p, j] = (wy_f * yf + wy_b * yb) / (wy_f + wy_b)
            fused_vis[p, j] = max(f_cyc_vis[p, j] if f_mask[p, j] else 0.0, b_cyc_vis[p, j] if b_mask[p, j] else 0.0)

    y_hint = smooth_periodic(y_hint[:, :, None], win=13, poly=3)[:, :, 0]

    if use_2d:
        f_cyc_2d, _, _ = build_periodic_cycle(f_xz, f_vis, f_val, 0, period)
        b_cyc_2d, _, _ = build_periodic_cycle(b_xz, b_vis, b_val, lag, period)
        f_2d_fill = interpolate_cyclic(f_cyc_2d, f_mask)
        b_2d_fill = interpolate_cyclic(b_cyc_2d, b_mask)

        fused_xz = np.zeros((period, len(names), 2), dtype=np.float64)
        for p in range(period):
            for j in range(len(names)):
                wf = (f_cyc_vis[p, j] ** 2) if f_mask[p, j] else 0.0
                wb = (b_cyc_vis[p, j] ** 2) if b_mask[p, j] else 0.0
                if j in left_arm_ids:
                    wb *= 0.05
                if wf + wb < 1e-6:
                    fused_xz[p, j] = f_2d_fill[p, j] if f_counts[j] >= b_counts[j] else b_2d_fill[p, j]
                else:
                    fused_xz[p, j] = (wf * f_2d_fill[p, j] + wb * b_2d_fill[p, j]) / (wf + wb)

        fused_xz = smooth_periodic(fused_xz, win=11, poly=3)
        pos_3d = reconstruct_3d_with_pythagorean_depth(names, fused_xz, y_hint, forward_lean_base, foot_stagger_y)
        return smooth_periodic(pos_3d, win=9, poly=3), fused_vis

    fused_3d = np.zeros_like(f_3d_fill)
    for p in range(period):
        for j in range(len(names)):
            wf = (f_cyc_vis[p, j] ** 2) if f_mask[p, j] else 0.0
            wb = (b_cyc_vis[p, j] ** 2) if b_mask[p, j] else 0.0
            if wf + wb < 1e-6:
                fused_3d[p, j] = f_3d_fill[p, j] if f_counts[j] >= b_counts[j] else b_3d_fill[p, j]
            else:
                fused_3d[p, j] = (wf * f_3d_fill[p, j] + wb * b_3d_fill[p, j]) / (wf + wb)
            fused_3d[p, j, 1] = y_hint[p, j]
    return smooth_periodic(fused_3d, win=13, poly=3), fused_vis


def find_ready_start_phase(names, cyc_pos):
    idx = {n: i for i, n in enumerate(names)}
    rw = cyc_pos[:, idx["right_wrist"]]
    period = len(rw)
    # Locate contact sweep (widest right X) and step back ~52% of cycle to the low ready stance just before coil begins.
    widest_right = int(np.argmin(rw[:, 0]))
    min_bs = int(np.argmin(rw[:, 2]))
    peak_ft = int(np.argmax(rw[:, 2]))
    start_p = (widest_right - int(round(period * 0.525))) % period
    return start_p, min_bs, widest_right, peak_ft


def resample_cycle(cyc_pos, cyc_vis, start_phase, target_frames):
    period, n_joints, _ = cyc_pos.shape
    rolled_pos = np.roll(cyc_pos, -start_phase, axis=0)
    rolled_vis = np.roll(cyc_vis, -start_phase, axis=0)
    closed_pos = np.concatenate([rolled_pos, rolled_pos[:1]], axis=0)
    closed_vis = np.concatenate([rolled_vis, rolled_vis[:1]], axis=0)

    t_in = np.linspace(0.0, 1.0, period + 1)
    t_out = np.linspace(0.0, 1.0, target_frames)

    out_pos = np.zeros((target_frames, n_joints, 3), dtype=np.float64)
    out_vis = np.zeros((target_frames, n_joints), dtype=np.float64)
    for j in range(n_joints):
        for ax in range(3):
            cs = CubicSpline(t_in, closed_pos[:, j, ax], bc_type="periodic")
            out_pos[:, j, ax] = cs(t_out)
        out_vis[:, j] = np.interp(t_out, t_in, closed_vis[:, j])
    return out_pos, out_vis


def write_pose_json(out_path, action_name, fps, names, pos_blender, vis, args):
    frames_out = []
    n_frames = len(pos_blender)
    for i in range(n_frames):
        lm_dict = {}
        vis_dict = {}
        for j, name in enumerate(names):
            bx, by, bz = pos_blender[i, j]
            lm_dict[name] = [round(float(bx), 5), round(float(-bz), 5), round(float(by), 5)]
            vis_dict[name] = round(float(vis[i, j]), 3)
        frames_out.append({
            "frame": i,
            "t": round(float(i / fps), 5),
            "landmarks_mp": lm_dict,
            "visibility": vis_dict,
        })

    idx = {n: i for i, n in enumerate(names)}
    leg_ids = [idx["left_knee"], idx["right_knee"], idx["left_ankle"], idx["right_ankle"]]
    leg_vis_mean = float(np.mean(vis[:, leg_ids]))

    payload = {
        "schema_version": 1,
        "action_name": action_name,
        "source_video": f"multiview_2d_pythagorean({Path(args.front).name} + {Path(args.back).name})",
        "fps": float(fps),
        "frame_count": n_frames,
        "detected_frames": n_frames,
        "detection_ratio": 1.0,
        "leg_visibility_mean": round(leg_vis_mean, 4),
        "camera_yaw_deg": 0.0,
        "mirror_x": False,
        "loop": bool(args.loop),
        "default_shot_mode": args.shot_mode,
        "default_topspin": float(args.topspin),
        "default_sidespin": float(args.sidespin),
        "frames": frames_out,
    }
    Path(out_path).parent.mkdir(parents=True, exist_ok=True)
    with open(out_path, "w", encoding="utf-8") as f:
        json.dump(payload, f, indent=2)
    print(f"FUSED POSE WRITTEN: action={action_name} frames={n_frames} fps={fps} leg_vis={leg_vis_mean:.2f} -> {out_path}")


def main():
    p = argparse.ArgumentParser(description="Fuse synchronized front and back MediaPipe .pose.json views using 2D-exact screen coordinates and Pythagorean foreshortening depth.")
    p.add_argument("--front", required=True)
    p.add_argument("--back", required=True)
    p.add_argument("--output", required=True)
    p.add_argument("--action-name", required=True)
    p.add_argument("--period-frames", type=int, required=True)
    p.add_argument("--target-frames", type=int, default=36)
    p.add_argument("--fps", type=float, default=30.0)
    p.add_argument("--start-phase", type=int, default=None)
    p.add_argument("--forward-lean-m", type=float, default=0.22)
    p.add_argument("--foot-stagger-m", type=float, default=0.28)
    p.add_argument("--shot-mode", type=str, default="DRIVE", choices=["DRIVE", "CHOP", "PUSH", "FLAT_HIT"])
    p.add_argument("--topspin", type=float, default=0.95)
    p.add_argument("--sidespin", type=float, default=0.0)
    p.add_argument("--loop", action="store_true")
    args = p.parse_args()

    with open(args.front, "r", encoding="utf-8") as f:
        front_data = json.load(f)
    with open(args.back, "r", encoding="utf-8") as f:
        back_data = json.load(f)

    names = list(front_data["frames"][0]["landmarks_mp"].keys())
    cyc_pos, cyc_vis = fuse_front_and_back(
        names, front_data, back_data, args.period_frames, args.forward_lean_m, args.foot_stagger_m
    )
    auto_start, min_bs, widest_r, peak_ft = find_ready_start_phase(names, cyc_pos)
    start_phase = args.start_phase if args.start_phase is not None else auto_start
    print(
        f"CYCLE PHASES (period={args.period_frames}): start_ready={start_phase}, "
        f"min_backswing={min_bs}, widest_contact={widest_r}, peak_followthrough={peak_ft}"
    )

    out_pos, out_vis = resample_cycle(cyc_pos, cyc_vis, start_phase, args.target_frames)
    idx = {n: i for i, n in enumerate(names)}
    print("=== RESAMPLED 2D-EXACT + PYTHAGOREAN 3D TRAJECTORY ===")
    sample_ks = [int(round((args.target_frames - 1) * k / 7.0)) for k in range(8)]
    for k_i, i in enumerate(sample_ks):
        rw = out_pos[i, idx["right_wrist"]]
        lw = out_pos[i, idx["left_wrist"]]
        sh_m = 0.5 * (out_pos[i, idx["left_shoulder"]] + out_pos[i, idx["right_shoulder"]])
        sh = out_pos[i, idx["left_shoulder"]] - out_pos[i, idx["right_shoulder"]]
        hp = out_pos[i, idx["left_hip"]] - out_pos[i, idx["right_hip"]]
        sh_yaw = np.degrees(np.arctan2(sh[1], sh[0]))
        hp_yaw = np.degrees(np.arctan2(hp[1], hp[0]))
        lean_deg = np.degrees(np.arctan2(-sh_m[1], sh_m[2]))
        print(
            f"Tile{k_i} F{i:02d}: rw=({rw[0]:+.2f},{rw[1]:+.2f},{rw[2]:+.2f}) "
            f"lw=({lw[0]:+.2f},{lw[1]:+.2f},{lw[2]:+.2f}) "
            f"lean={lean_deg:4.1f}deg sh_yaw={sh_yaw:+5.1f} hp_yaw={hp_yaw:+5.1f}"
        )

    write_pose_json(args.output, args.action_name, args.fps, names, out_pos, out_vis, args)


if __name__ == "__main__":
    main()
