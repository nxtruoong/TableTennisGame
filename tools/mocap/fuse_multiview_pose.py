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
    pos = np.zeros((n_frames, len(names), 3), dtype=np.float64)
    vis = np.zeros((n_frames, len(names)), dtype=np.float64)

    for i, fr in enumerate(data["frames"]):
        lms = fr["landmarks_mp"]
        vs = fr["visibility"]
        for j, name in enumerate(names):
            lm = lms[name]
            x = -lm[0] if mirror_x else lm[0]
            y = lm[2]
            z = -lm[1]
            pos[i, j] = rot_z @ np.array([x, y, z], dtype=np.float64)
            vis[i, j] = float(vs[name])
    return names, pos, vis


def build_valid_frame_mask(names, pos):
    idx = {n: i for i, n in enumerate(names)}
    sh_dx = pos[:, idx["left_shoulder"], 0] - pos[:, idx["right_shoulder"], 0]
    hip_dx = pos[:, idx["left_hip"], 0] - pos[:, idx["right_hip"], 0]
    valid = (sh_dx > 0.06) & (hip_dx > 0.03)

    rw = pos[:, idx["right_wrist"]]
    lw = pos[:, idx["left_wrist"]]
    rw_vel = np.linalg.norm(np.diff(rw, axis=0, prepend=rw[:1]), axis=1)
    lw_vel = np.linalg.norm(np.diff(lw, axis=0, prepend=lw[:1]), axis=1)
    valid &= (rw_vel < 0.12) & (lw_vel < 0.12)
    # Dilate invalid mask by 2 frames so transition frames adjacent to L/R swaps are rejected too.
    bad = ~valid
    bad_dil = bad.copy()
    for shift in (-2, -1, 1, 2):
        bad_dil |= np.roll(bad, shift)
    bad_dil[0] = bad[0]
    bad_dil[-1] = bad[-1]
    return ~bad_dil


def find_phase_offset(names, front_pos, front_valid, back_pos, back_valid, period):
    idx = {n: i for i, n in enumerate(names)}
    # Align on screen-plane (X, Z) where Front and Back views share exact orthographic geometry
    # without monocular Y-depth bias, weighting the fast-moving right arm highest.
    arm_joints = [idx["right_wrist"], idx["right_elbow"]]
    body_joints = [idx["right_shoulder"], idx["left_shoulder"], idx["right_knee"], idx["left_knee"]]
    nf, nb = len(front_pos), len(back_pos)

    best_err = 1e9
    best_lag = 0
    for lag in range(-period // 2, period // 2 + 1):
        diffs = []
        for fi in range(nf):
            bi = fi + lag
            if bi < 0 or bi >= nb:
                continue
            if not (front_valid[fi] and back_valid[bi]):
                continue
            d_arm = np.linalg.norm(front_pos[fi, arm_joints][:, [0, 2]] - back_pos[bi, arm_joints][:, [0, 2]], axis=1)
            d_body = np.linalg.norm(front_pos[fi, body_joints][:, [0, 2]] - back_pos[bi, body_joints][:, [0, 2]], axis=1)
            diffs.append(float(2.0 * np.mean(d_arm) + np.mean(d_body)))
        if len(diffs) >= 80:
            score = float(np.mean(np.sort(diffs)[: int(len(diffs) * 0.8)]))
            if score < best_err:
                best_err = score
                best_lag = lag
    return best_lag, best_err


def wrap_sample(arr, indices, period):
    out = np.zeros((len(indices),) + arr.shape[1:], dtype=arr.dtype)
    n = len(arr)
    for k, idx_raw in enumerate(indices):
        candidates = []
        for shift in (-period, 0, period, 2 * period):
            j = idx_raw + shift
            if 0 <= j < n:
                candidates.append(j)
        if candidates:
            out[k] = arr[candidates[0]]
    return out


def build_periodic_view_cycle(pos, vis, valid, start_idx, period):
    n_frames = len(pos)
    n_joints = pos.shape[1]
    cyc_pos = np.zeros((period, n_joints, 3), dtype=np.float64)
    cyc_vis = np.zeros((period, n_joints), dtype=np.float64)
    cyc_val = np.zeros((period,), dtype=bool)

    for p in range(period):
        matches = []
        for k in (-2, -1, 0, 1, 2):
            idx = start_idx + p + k * period
            if 0 <= idx < n_frames and valid[idx]:
                matches.append(idx)
        if matches:
            cyc_pos[p] = np.mean(pos[matches], axis=0)
            cyc_vis[p] = np.mean(vis[matches], axis=0)
            cyc_val[p] = True
    return cyc_pos, cyc_vis, cyc_val


def interpolate_cyclic_gaps(pos, mask):
    period, n_joints, _ = pos.shape
    filled = pos.copy()
    t_all = np.arange(period, dtype=np.float64)

    for j in range(n_joints):
        good = np.where(mask[:, j])[0]
        if len(good) == 0:
            continue
        if len(good) == period:
            continue
        t_ext = np.concatenate([good - period, good, good + period]).astype(np.float64)
        for ax in range(3):
            v_ext = np.concatenate([pos[good, j, ax], pos[good, j, ax], pos[good, j, ax]])
            filled[:, j, ax] = np.interp(t_all, t_ext, v_ext)
    return filled


def fuse_front_and_back(names, front_data, back_data, period):
    _, f_pos, f_vis = mp_to_blender_array(front_data)
    _, b_pos, b_vis = mp_to_blender_array(back_data)

    f_val = build_valid_frame_mask(names, f_pos)
    b_val = build_valid_frame_mask(names, b_pos)
    lag, med_err = find_phase_offset(names, f_pos, f_val, b_pos, b_val, period)

    print(
        f"MULTIVIEW ALIGNMENT: lag(back-front)={lag} frames, median_joint_err={med_err:.4f} m, "
        f"valid_front={int(f_val.sum())}/{len(f_val)}, valid_back={int(b_val.sum())}/{len(b_val)}"
    )

    f_cyc_pos, f_cyc_vis, f_cyc_val = build_periodic_view_cycle(f_pos, f_vis, f_val, 0, period)
    b_cyc_pos, b_cyc_vis, b_cyc_val = build_periodic_view_cycle(b_pos, b_vis, b_val, lag, period)

    f_mask = f_cyc_val[:, None] & (f_cyc_vis >= 0.25)
    b_mask = b_cyc_val[:, None] & (b_cyc_vis >= 0.25)

    f_filled = interpolate_cyclic_gaps(f_cyc_pos, f_mask)
    b_filled = interpolate_cyclic_gaps(b_cyc_pos, b_mask)

    idx = {n: i for i, n in enumerate(names)}
    right_arm_ids = {idx["right_elbow"], idx["right_wrist"], idx["right_pinky"], idx["right_index"], idx["right_thumb"]}
    left_arm_ids = {idx["left_elbow"], idx["left_wrist"], idx["left_pinky"], idx["left_index"], idx["left_thumb"]}

    fused_pos = np.zeros_like(f_filled)
    fused_vis = np.zeros((period, len(names)), dtype=np.float64)
    f_joint_counts = f_mask.sum(axis=0)
    b_joint_counts = b_mask.sum(axis=0)

    for p in range(period):
        for j in range(len(names)):
            wf = (f_cyc_vis[p, j] ** 2) if f_mask[p, j] else 0.0
            wb = (b_cyc_vis[p, j] ** 2) if b_mask[p, j] else 0.0

            if j in left_arm_ids:
                wb *= 0.05

            if wf + wb < 1e-6:
                use_front = f_joint_counts[j] >= b_joint_counts[j]
                fused_pos[p, j] = f_filled[p, j] if use_front else b_filled[p, j]
                fused_vis[p, j] = 0.65 if (f_joint_counts[j] > 0 or b_joint_counts[j] > 0) else 0.0
                continue

            # X and Z are screen-plane coordinates visible cleanly in both views.
            xz_f = f_filled[p, j, [0, 2]]
            xz_b = b_filled[p, j, [0, 2]]
            xz = (wf * xz_f + wb * xz_b) / (wf + wb)

            # For Y depth, trust the back camera when the right arm coils behind the hips,
            # and trust the front camera when arms are in front of the torso.
            yf = f_filled[p, j, 1]
            yb = b_filled[p, j, 1]
            wy_f, wy_b = wf, wb
            if j in right_arm_ids:
                if b_mask[p, j] and b_cyc_vis[p, j] >= 0.55 and yb > -0.02:
                    wy_b *= 4.0
                elif f_mask[p, j] and f_cyc_vis[p, j] >= 0.65 and yf < -0.10:
                    wy_f *= 4.0
            elif j in (idx["left_shoulder"], idx["right_shoulder"]):
                # Front view captures full ~55-60 deg shoulder coil seen in top-down ground truth.
                if f_mask[p, j]:
                    wy_f *= 2.0

            y_fused = (wy_f * yf + wy_b * yb) / (wy_f + wy_b)
            fused_pos[p, j] = np.array([xz[0], y_fused, xz[1]], dtype=np.float64)
            fused_vis[p, j] = max(f_cyc_vis[p, j] if f_mask[p, j] else 0.0, b_cyc_vis[p, j] if b_mask[p, j] else 0.0)

    # Periodic Savitzky-Golay smoothing (tile 3x so wrap boundary has zero edge artifact).
    tiled = np.concatenate([fused_pos, fused_pos, fused_pos], axis=0)
    win = 15 if period >= 45 else 7
    smoothed = savgol_filter(tiled, window_length=win, polyorder=3, axis=0)[period : 2 * period]
    return smoothed, fused_vis


def find_ready_start_phase(names, cyc_pos):
    idx = {n: i for i, n in enumerate(names)}
    rw = cyc_pos[:, idx["right_wrist"]]
    sh_v = cyc_pos[:, idx["left_shoulder"]] - cyc_pos[:, idx["right_shoulder"]]
    sh_yaw = np.degrees(np.arctan2(sh_v[:, 1], sh_v[:, 0]))
    period = len(rw)

    # Locate peak follow-through (highest right wrist Z) and deepest backswing (lowest right wrist Z).
    peak_ft = int(np.argmax(rw[:, 2]))
    min_bs = int(np.argmin(rw[:, 2]))

    # Ready stance sits on the recovery arc between peak_ft and min_bs where the right wrist has returned
    # forward in front of the torso (Y < -0.25), shoulder yaw is near square, and windup has not started yet.
    rw_vel = np.linalg.norm(np.roll(rw, -1, axis=0) - np.roll(rw, 1, axis=0), axis=1) * 0.5
    best_p = peak_ft
    best_score = 1e9
    dist_ft_to_bs = (min_bs - peak_ft) % period
    for offset in range(int(dist_ft_to_bs * 0.20), int(dist_ft_to_bs * 0.72)):
        p = (peak_ft + offset) % period
        score = (
            abs(sh_yaw[p] + 4.0) * 0.025
            + abs(rw[p, 2] - 0.30) * 1.4
            + max(0.0, rw[p, 1] + 0.25) * 3.0
            + rw_vel[p] * 12.0
        )
        if score < best_score:
            best_score = score
            best_p = p

    return best_p, min_bs, peak_ft


def resample_cycle(cyc_pos, cyc_vis, start_phase, target_frames):
    period, n_joints, _ = cyc_pos.shape
    rolled_pos = np.roll(cyc_pos, -start_phase, axis=0)
    rolled_vis = np.roll(cyc_vis, -start_phase, axis=0)

    # Append frame 0 at the end for exact periodic closure.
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
            # Inverse of det=+1 mp_to_blender(X=+mp.x, Y=+mp.z, Z=-mp.y):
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
        "source_video": f"multiview_fused({Path(args.front).name} + {Path(args.back).name})",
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
    p = argparse.ArgumentParser(description="Fuse synchronized front and back MediaPipe .pose.json views into a single 3D pose clip.")
    p.add_argument("--front", required=True)
    p.add_argument("--back", required=True)
    p.add_argument("--output", required=True)
    p.add_argument("--action-name", required=True)
    p.add_argument("--period-frames", type=int, required=True)
    p.add_argument("--target-frames", type=int, default=34)
    p.add_argument("--fps", type=float, default=30.0)
    p.add_argument("--start-phase", type=int, default=None)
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
    cyc_pos, cyc_vis = fuse_front_and_back(names, front_data, back_data, args.period_frames)
    auto_start, min_bs, peak_ft = find_ready_start_phase(names, cyc_pos)
    start_phase = args.start_phase if args.start_phase is not None else auto_start
    print(f"CYCLE PHASES (period={args.period_frames}): start_ready={start_phase}, min_backswing={min_bs}, peak_followthrough={peak_ft}")

    out_pos, out_vis = resample_cycle(cyc_pos, cyc_vis, start_phase, args.target_frames)

    idx = {n: i for i, n in enumerate(names)}
    print("=== RESAMPLED FUSED TRAJECTORY ===")
    for i in range(0, len(out_pos), 3):
        rw = out_pos[i, idx["right_wrist"]]
        lw = out_pos[i, idx["left_wrist"]]
        sh = out_pos[i, idx["left_shoulder"]] - out_pos[i, idx["right_shoulder"]]
        hp = out_pos[i, idx["left_hip"]] - out_pos[i, idx["right_hip"]]
        sh_yaw = np.degrees(np.arctan2(sh[1], sh[0]))
        hp_yaw = np.degrees(np.arctan2(hp[1], hp[0]))
        print(
            f"F{i:02d} (t={i/args.fps:.2f}s): "
            f"rw=({rw[0]:+.2f},{rw[1]:+.2f},{rw[2]:+.2f}) "
            f"lw=({lw[0]:+.2f},{lw[1]:+.2f},{lw[2]:+.2f}) "
            f"sh_yaw={sh_yaw:+5.1f} hp_yaw={hp_yaw:+5.1f}"
        )

    write_pose_json(args.output, args.action_name, args.fps, names, out_pos, out_vis, args)


if __name__ == "__main__":
    main()
