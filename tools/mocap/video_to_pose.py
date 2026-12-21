import argparse
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

import cv2
import mediapipe as mp
from mediapipe.tasks import python as mp_python
from mediapipe.tasks.python import vision as mp_vision
import numpy as np
from scipy.signal import savgol_filter

LANDMARK_NAMES = [
    "nose",
    "left_eye_inner",
    "left_eye",
    "left_eye_outer",
    "right_eye_inner",
    "right_eye",
    "right_eye_outer",
    "left_ear",
    "right_ear",
    "mouth_left",
    "mouth_right",
    "left_shoulder",
    "right_shoulder",
    "left_elbow",
    "right_elbow",
    "left_wrist",
    "right_wrist",
    "left_pinky",
    "right_pinky",
    "left_index",
    "right_index",
    "left_thumb",
    "right_thumb",
    "left_hip",
    "right_hip",
    "left_knee",
    "right_knee",
    "left_ankle",
    "right_ankle",
    "left_heel",
    "right_heel",
    "left_foot_index",
    "right_foot_index",
]

POSE_EDGES = [
    (11, 12), (11, 23), (12, 24), (23, 24),
    (11, 13), (13, 15), (12, 14), (14, 16),
    (23, 25), (25, 27), (27, 29), (27, 31),
    (24, 26), (26, 28), (28, 30), (28, 32),
]

DEFAULT_MODEL = Path(__file__).resolve().parent / "models" / "pose_landmarker_heavy.task"


def parse_crop(crop_str):
    if not crop_str:
        return None
    parts = [float(p.strip()) for p in crop_str.split(",")]
    if len(parts) != 4:
        raise ValueError("--crop must be x0,y0,x1,y1 in normalized [0..1] coordinates")
    x0, y0, x1, y1 = parts
    if not (0.0 <= x0 < x1 <= 1.0 and 0.0 <= y0 < y1 <= 1.0):
        raise ValueError(f"Invalid normalized crop bounds: {parts}")
    return (x0, y0, x1, y1)


def prepare_clip_with_ffmpeg(video_path, start_sec, end_sec, target_fps, work_dir):
    if start_sec is None and end_sec is None and target_fps is None:
        return Path(video_path)

    out_path = Path(work_dir) / "trimmed.mp4"
    cmd = ["ffmpeg", "-y", "-hide_banner", "-loglevel", "error"]
    if start_sec is not None:
        cmd.extend(["-ss", f"{start_sec:.3f}"])
    cmd.extend(["-i", str(video_path)])
    if end_sec is not None:
        duration = end_sec - (start_sec or 0.0)
        if duration <= 0.0:
            raise ValueError("--end must be greater than --start")
        cmd.extend(["-t", f"{duration:.3f}"])
    if target_fps is not None:
        cmd.extend(["-vf", f"fps={target_fps}"])
    cmd.extend(["-c:v", "libx264", "-preset", "veryfast", "-crf", "18", "-an", str(out_path)])
    subprocess.run(cmd, check=True)
    return out_path


def interpolate_and_smooth(raw_world, raw_vis, smooth_window, polyorder):
    n_frames, n_lm, _ = raw_world.shape
    filled = raw_world.copy()
    valid_mask = np.isfinite(raw_world[:, :, 0]) & (raw_vis >= 0.25)

    for j in range(n_lm):
        good_idx = np.where(valid_mask[:, j])[0]
        if len(good_idx) == 0:
            filled[:, j, :] = 0.0
            continue
        if len(good_idx) == 1:
            filled[:, j, :] = raw_world[good_idx[0], j, :]
            continue
        all_idx = np.arange(n_frames)
        for axis in range(3):
            filled[:, j, axis] = np.interp(all_idx, good_idx, raw_world[good_idx, j, axis])

    win = int(smooth_window)
    if win % 2 == 0:
        win += 1
    win = min(win, n_frames if n_frames % 2 == 1 else n_frames - 1)
    if win >= max(5, polyorder + 2):
        smoothed = savgol_filter(filled, window_length=win, polyorder=polyorder, axis=0)
    else:
        smoothed = filled
    return smoothed, valid_mask


def draw_debug_overlay(frame_bgr, landmarks_2d, crop_px):
    vis_frame = frame_bgr.copy()
    h, w = vis_frame.shape[:2]
    x0, y0, x1, y1 = crop_px
    cw, ch = x1 - x0, y1 - y0
    cv2.rectangle(vis_frame, (x0, y0), (x1, y1), (80, 220, 255), 2)

    if landmarks_2d is not None:
        pts = []
        for lm in landmarks_2d:
            px = int(x0 + lm.x * cw)
            py = int(y0 + lm.y * ch)
            pts.append((px, py, getattr(lm, "visibility", 1.0)))
        for a, b in POSE_EDGES:
            if pts[a][2] >= 0.25 and pts[b][2] >= 0.25:
                cv2.line(vis_frame, (pts[a][0], pts[a][1]), (pts[b][0], pts[b][1]), (60, 255, 140), 2)
        for idx, (px, py, v) in enumerate(pts):
            if v >= 0.25:
                color = (0, 140, 255) if idx in (12, 14, 16) else (255, 255, 255)
                cv2.circle(vis_frame, (px, py), 4, color, -1)
    return vis_frame


def extract_pose(args):
    model_path = Path(args.model)
    if not model_path.exists():
        raise FileNotFoundError(f"MediaPipe model not found: {model_path}")

    crop_norm = parse_crop(args.crop)
    with tempfile.TemporaryDirectory() as tmp_dir:
        clip_path = prepare_clip_with_ffmpeg(args.video, args.start, args.end, args.fps, tmp_dir)

        cap = cv2.VideoCapture(str(clip_path))
        if not cap.isOpened():
            raise RuntimeError(f"Failed to open video: {clip_path}")

        fps = cap.get(cv2.CAP_PROP_FPS) or 30.0
        width = int(cap.get(cv2.CAP_PROP_FRAME_WIDTH))
        height = int(cap.get(cv2.CAP_PROP_FRAME_HEIGHT))

        if crop_norm:
            x0 = int(round(crop_norm[0] * width))
            y0 = int(round(crop_norm[1] * height))
            x1 = int(round(crop_norm[2] * width))
            y1 = int(round(crop_norm[3] * height))
        else:
            x0, y0, x1, y1 = 0, 0, width, height

        base_options = mp_python.BaseOptions(model_asset_path=str(model_path))
        options = mp_vision.PoseLandmarkerOptions(
            base_options=base_options,
            running_mode=mp_vision.RunningMode.VIDEO,
            num_poses=1,
            min_pose_detection_confidence=args.min_confidence,
            min_pose_presence_confidence=args.min_confidence,
            min_tracking_confidence=args.min_confidence,
        )

        debug_writer = None
        if args.debug_video:
            Path(args.debug_video).parent.mkdir(parents=True, exist_ok=True)
            fourcc = cv2.VideoWriter_fourcc(*"mp4v")
            debug_writer = cv2.VideoWriter(str(args.debug_video), fourcc, fps, (width, height))

        raw_world_list = []
        raw_2d_list = []
        raw_vis_list = []
        timestamps = []
        detected_count = 0

        with mp_vision.PoseLandmarker.create_from_options(options) as landmarker:
            frame_idx = 0
            while True:
                ok, frame_bgr = cap.read()
                if not ok:
                    break
                crop_bgr = frame_bgr[y0:y1, x0:x1]
                crop_rgb = cv2.cvtColor(crop_bgr, cv2.COLOR_BGR2RGB)
                mp_image = mp.Image(image_format=mp.ImageFormat.SRGB, data=crop_rgb)
                ts_ms = int(round((frame_idx / fps) * 1000.0))
                res = landmarker.detect_for_video(mp_image, ts_ms)

                world_arr = np.full((len(LANDMARK_NAMES), 3), np.nan, dtype=np.float64)
                img2d_arr = np.full((len(LANDMARK_NAMES), 2), np.nan, dtype=np.float64)
                vis_arr = np.zeros((len(LANDMARK_NAMES),), dtype=np.float64)
                lm2d = None

                if res.pose_world_landmarks and len(res.pose_world_landmarks) > 0:
                    detected_count += 1
                    w_lms = res.pose_world_landmarks[0]
                    lm2d = res.pose_landmarks[0] if res.pose_landmarks else None
                    for j, lm in enumerate(w_lms):
                        world_arr[j, 0] = lm.x
                        world_arr[j, 1] = lm.y
                        world_arr[j, 2] = lm.z
                        vis_arr[j] = getattr(lm, "visibility", 1.0)
                    if lm2d is not None:
                        cw, ch = float(x1 - x0), float(y1 - y0)
                        for j, lm in enumerate(lm2d):
                            img2d_arr[j, 0] = x0 + lm.x * cw
                            img2d_arr[j, 1] = y0 + lm.y * ch

                if debug_writer is not None:
                    debug_writer.write(draw_debug_overlay(frame_bgr, lm2d, (x0, y0, x1, y1)))

                raw_world_list.append(world_arr)
                raw_2d_list.append(img2d_arr)
                raw_vis_list.append(vis_arr)
                timestamps.append(frame_idx / fps)
                frame_idx += 1

        cap.release()
        if debug_writer is not None:
            debug_writer.release()

    if len(raw_world_list) == 0:
        raise RuntimeError("No frames read from video")

    raw_world = np.stack(raw_world_list, axis=0)
    raw_2d = np.stack(raw_2d_list, axis=0)
    raw_vis = np.stack(raw_vis_list, axis=0)
    smoothed_world, valid_mask = interpolate_and_smooth(
        raw_world, raw_vis, args.smooth_window, args.smooth_polyorder
    )

    frames_out = []
    for i in range(len(timestamps)):
        lm_dict = {}
        lm2d_dict = {}
        vis_dict = {}
        for j, name in enumerate(LANDMARK_NAMES):
            lm_dict[name] = [
                round(float(smoothed_world[i, j, 0]), 5),
                round(float(smoothed_world[i, j, 1]), 5),
                round(float(smoothed_world[i, j, 2]), 5),
            ]
            if np.isfinite(raw_2d[i, j, 0]):
                lm2d_dict[name] = [round(float(raw_2d[i, j, 0]), 2), round(float(raw_2d[i, j, 1]), 2)]
            vis_dict[name] = round(float(raw_vis[i, j]), 3)
        frames_out.append({
            "frame": i,
            "t": round(float(timestamps[i]), 5),
            "landmarks_mp": lm_dict,
            "landmarks_2d": lm2d_dict,
            "visibility": vis_dict,
        })

    leg_indices = [25, 26, 27, 28]
    leg_visibility_mean = float(np.mean(raw_vis[:, leg_indices]))

    payload = {
        "schema_version": 1,
        "action_name": args.action_name,
        "source_video": str(Path(args.video).resolve()),
        "image_size": [width, height],
        "fps": round(float(fps), 3),
        "frame_count": len(frames_out),
        "detected_frames": detected_count,
        "detection_ratio": round(detected_count / max(len(frames_out), 1), 4),
        "leg_visibility_mean": round(leg_visibility_mean, 4),
        "camera_yaw_deg": float(args.camera_yaw_deg),
        "mirror_x": bool(args.mirror_x),
        "loop": bool(args.loop),
        "default_shot_mode": args.shot_mode,
        "default_topspin": float(args.topspin),
        "default_sidespin": float(args.sidespin),
        "frames": frames_out,
    }

    out_path = Path(args.output)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    with open(out_path, "w", encoding="utf-8") as f:
        json.dump(payload, f, indent=2)

    print(
        f"EXTRACTED POSE: action={args.action_name} frames={len(frames_out)} "
        f"detected={detected_count}/{len(frames_out)} leg_vis={leg_visibility_mean:.2f} -> {out_path}"
    )


def build_parser():
    p = argparse.ArgumentParser(description="Extract smoothed 3D MediaPipe pose clips from table tennis videos.")
    p.add_argument("--video", required=True, help="Path to source .mp4/.webm video")
    p.add_argument("--output", required=True, help="Output .pose.json path")
    p.add_argument("--action-name", required=True, help="Target Godot/Blender animation clip name")
    p.add_argument("--start", type=float, default=None, help="Clip start time in seconds")
    p.add_argument("--end", type=float, default=None, help="Clip end time in seconds")
    p.add_argument("--fps", type=float, default=30.0, help="Resampled output FPS (default 30)")
    p.add_argument("--crop", type=str, default=None, help="Normalized player crop box x0,y0,x1,y1 in [0..1]")
    p.add_argument("--camera-yaw-deg", type=float, default=0.0, help="Yaw alignment deg from video camera to player forward (-Y)")
    p.add_argument("--mirror-x", action="store_true", help="Mirror left/right (useful for converting left-handed clips to right-handed)")
    p.add_argument("--loop", action="store_true", help="Mark clip as looping (idle/footwork)")
    p.add_argument("--shot-mode", type=str, default="DRIVE", choices=["DRIVE", "CHOP", "PUSH", "FLAT_HIT"])
    p.add_argument("--topspin", type=float, default=0.0, help="Default nominal topspin [-1..1] for clip rest tilt")
    p.add_argument("--sidespin", type=float, default=0.0, help="Default nominal sidespin [-1..1] for clip rest tilt")
    p.add_argument("--smooth-window", type=int, default=7, help="Savitzky-Golay smoothing window (odd frames)")
    p.add_argument("--smooth-polyorder", type=int, default=2, help="Savitzky-Golay polynomial order")
    p.add_argument("--min-confidence", type=float, default=0.35, help="MediaPipe detection/tracking threshold")
    p.add_argument("--model", type=str, default=str(DEFAULT_MODEL), help="Path to pose_landmarker_heavy.task")
    p.add_argument("--debug-video", type=str, default=None, help="Optional annotated debug overlay .mp4 path")
    return p


if __name__ == "__main__":
    extract_pose(build_parser().parse_args())
