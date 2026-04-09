import os, math, argparse, time
import cv2
import numpy as np
import pandas as pd
import mediapipe as mp

# --- MediaPipe Tasks aliases
BaseOptions = mp.tasks.BaseOptions
VisionRunningMode = mp.tasks.vision.RunningMode
PoseLandmarker = mp.tasks.vision.PoseLandmarker
PoseLandmarkerOptions = mp.tasks.vision.PoseLandmarkerOptions

# Landmark indices (MediaPipe Pose: 33 pts)
NOSE = 0
LEFT_ANKLE, RIGHT_ANKLE = 27, 28
LEFT_HEEL, RIGHT_HEEL = 29, 30
LEFT_FOOT_INDEX, RIGHT_FOOT_INDEX = 31, 32
LEFT_HIP, RIGHT_HIP = 23, 24
LEFT_SHOULDER, RIGHT_SHOULDER = 11, 12
LEFT_KNEE, RIGHT_KNEE = 25, 26

def to_mp_image(bgr):
    rgb = cv2.cvtColor(bgr, cv2.COLOR_BGR2RGB)
    return mp.Image(image_format=mp.ImageFormat.SRGB, data=rgb)

def euclidean3(p1, p2):
    return math.sqrt((p1.x - p2.x)**2 + (p1.y - p2.y)**2 + (p1.z - p2.z)**2)

# calculate joint angles 
def angle_3pts(a, b, c):
    a = np.array(a); b = np.array(b); c = np.array(c)
    ab = a - b; cb = c - b
    denom = (np.linalg.norm(ab) * np.linalg.norm(cb) + 1e-9)
    cosang = float(np.clip(np.dot(ab, cb) / denom, -1.0, 1.0))
    return math.degrees(math.acos(cosang))

def standing_confidence(world_pts):
    def P(i):
        p = world_pts[i]
        return (p.x, p.y, p.z)
    left_leg  = 180 - abs(180 - angle_3pts(P(LEFT_HIP),  P(LEFT_KNEE),  P(LEFT_ANKLE)))
    right_leg = 180 - abs(180 - angle_3pts(P(RIGHT_HIP), P(RIGHT_KNEE), P(RIGHT_ANKLE)))
    left_side  = 180 - abs(180 - angle_3pts(P(LEFT_SHOULDER),  P(LEFT_HIP),  P(LEFT_ANKLE)))
    right_side = 180 - abs(180 - angle_3pts(P(RIGHT_SHOULDER), P(RIGHT_HIP), P(RIGHT_ANKLE)))
    vals = [left_leg, right_leg, left_side, right_side]
    return max(0.0, min(1.0, sum(v/180.0 for v in vals) / len(vals)))

def estimate_height_m(world_pts):
    top = world_pts[NOSE]
    bottoms = [world_pts[i] for i in
               [LEFT_HEEL, RIGHT_HEEL, LEFT_ANKLE, RIGHT_ANKLE, LEFT_FOOT_INDEX, RIGHT_FOOT_INDEX]]
    bottom = max(bottoms, key=lambda p: p.y)
    return euclidean3(top, bottom)

def draw_keypoints(frame, lms_img):
    """Draw simple dots for the 33 image-space landmarks."""
    vis = frame.copy()
    H, W = vis.shape[:2]
    if lms_img is not None:
        for p in lms_img:
            cv2.circle(vis, (int(p.x * W), int(p.y * H)), 3, (0, 255, 0), -1)
    return vis

def main():
    ap = argparse.ArgumentParser(description="Save per-frame pose landmarks + optional frame images, normalized to target FPS.")
    ap.add_argument("--video", required=True, help="Path to input video file")
    ap.add_argument("--model", required=True, help="Path to pose_landmarker .task model")
    ap.add_argument("--out_csv", default="out/landmarks.csv", help="CSV path to save 33-point landmarks")
    ap.add_argument("--preview", action="store_true", help="Show preview window with skeleton")
    ap.add_argument("--height_frames", type=int, default=25, help="Max frames to average for height while standing")
    ap.add_argument("--stand_thresh", type=float, default=0.6, help="Standing score threshold (0..1)")
    # Frame saving
    ap.add_argument("--save_raw_dir", default=None, help="Folder to save raw frames as images")
    ap.add_argument("--save_annotated_dir", default=None, help="Folder to save frames with keypoints drawn")
    ap.add_argument("--save_stride", type=int, default=1, help="Save every Nth OUTPUT frame (after 30-fps sampling)")
    # Target FPS normalization
    ap.add_argument("--target_fps", type=float, default=30.0, help="Normalize sampling to this FPS (default: 30)")
    args = ap.parse_args()

    # outputs
    os.makedirs(os.path.dirname(args.out_csv), exist_ok=True)
    if args.save_raw_dir:
        os.makedirs(args.save_raw_dir, exist_ok=True)
    if args.save_annotated_dir:
        os.makedirs(args.save_annotated_dir, exist_ok=True)

    cap = cv2.VideoCapture(args.video)
    if not cap.isOpened():
        raise RuntimeError(f"Cannot open video: {args.video}")
    src_fps = cap.get(cv2.CAP_PROP_FPS) or 0.0
    total_frames = int(cap.get(cv2.CAP_PROP_FRAME_COUNT) or 0)
    pad = max(5, len(str(total_frames)))  # zero-padding for filenames

    # Informative warnings
    if src_fps <= 0:
        print("[warn] Source FPS unknown; will treat each frame as consecutive and normalize timestamps to target fps.")
    elif src_fps < args.target_fps:
        print(f"[warn] Source FPS ({src_fps:.2f}) < target FPS ({args.target_fps:.2f}). "
              f"No duplication is performed; output will have <= {src_fps:.2f} unique frames per second.")

    options = PoseLandmarkerOptions(
        base_options=BaseOptions(model_asset_path=os.path.abspath(args.model)),
        running_mode=VisionRunningMode.VIDEO,
        num_poses=1,
        min_pose_detection_confidence=0.5,
        min_pose_presence_confidence=0.5,
        min_tracking_confidence=0.5,
        output_segmentation_masks=False
    )

 # It normalizes the FPS to exactly 30 FPS. This ensures that slow-motion or 60 FPS 
 # videos don't mess up the speed of your movements during training.

    rows = []
    height_samples, height_done = [], False

    # Sampling state
    src_idx = 0                 # index over all source frames read
    out_idx = 0                 # index over output frames after target-fps sampling
    next_keep_src = 0           # next source frame index to KEEP (computed from src_fps:target_fps ratio)
    # If src_fps unknown, keep every frame and assign target-fps timestamps
    ratio = (src_fps / args.target_fps) if (src_fps > 0 and args.target_fps > 0) else 1.0

    t0 = time.time()
    kept = 0

    with PoseLandmarker.create_from_options(options) as landmarker:
        while True:
            ok, frame = cap.read()
            if not ok:
                break

            # Decide whether to keep this source frame to hit target FPS without drift.
            keep_this = False
            if src_fps <= 0:
                # Unknown source FPS -> keep everything, assign 30-fps timestamps
                keep_this = True
            elif src_fps >= args.target_fps:
                # Keep frames at approximately every 'ratio' indices:
                # keep when src_idx crosses round(out_idx * ratio)
                expected_src_for_out = int(round(out_idx * ratio))
               
               #  MediaPipe to get 33 3D landmarks (x, y, z).
               #  It also estimates the person's height in the first few frames.
                if src_idx >= expected_src_for_out:
                    keep_this = True
            else:
                # src_fps < target_fps: we cannot create new frames. Keep all available frames.
                keep_this = True

            if keep_this:
                # Timestamp aligned to TARGET FPS (e.g., 30 fps)
                ts_ms = int((out_idx / args.target_fps) * 1000) if args.target_fps > 0 else int((src_idx / (src_fps or 30.0)) * 1000)

                mpimg = to_mp_image(frame)
                result = landmarker.detect_for_video(mpimg, ts_ms)

                lms_img = None
                if result and result.pose_landmarks:
                    lms_img = result.pose_landmarks[0]
                    lms_w   = result.pose_world_landmarks[0]

                    # estimate height in the first window while (roughly) standing
                    if not height_done:
                        score = standing_confidence(lms_w)
                        if score >= args.stand_thresh:
                            h = estimate_height_m(lms_w)
                            if h is not None:
                                height_samples.append(h)
                        if out_idx >= args.height_frames or len(height_samples) >= 10:
                            height_done = True

                    # save all 33 landmarks
                    for i, (p_img, p_w) in enumerate(zip(lms_img, lms_w)):
                        rows.append({
                            # normalized indices/timestamps @ target_fps
                            "frame": out_idx,
                            "ts_ms": ts_ms,
                            # original source frame index (for traceability)
                            "src_frame": src_idx,
                            # 2D image-space
                            "landmark_id": i,
                            "x": p_img.x,
                            "y": p_img.y,
                            "z": p_img.z,
                            "visibility": getattr(p_img, "visibility", None),
                            "presence": getattr(p_img, "presence", None),
                            # 3D world-space
                            "world_x": p_w.x,
                            "world_y": p_w.y,
                            "world_z": p_w.z
                        })

                # ---- Save frames as images (raw and/or annotated) ----
                if args.save_stride > 0 and (out_idx % args.save_stride == 0):
                    fname = f"frame_{out_idx:0{pad}d}.jpg"
                    if args.save_raw_dir:
                        cv2.imwrite(os.path.join(args.save_raw_dir, fname), frame)
                    if args.save_annotated_dir:
                        annotated = draw_keypoints(frame, lms_img)
                        cv2.imwrite(os.path.join(args.save_annotated_dir, fname), annotated)

                # optional on-screen preview
                if args.preview:
                    vis = draw_keypoints(frame, lms_img)
                    y0 = 30
                    if height_samples:
                        cv2.putText(vis, f"Height~{np.mean(height_samples):.2f} m",
                                    (10,y0), cv2.FONT_HERSHEY_SIMPLEX, 0.8, (255,255,255), 2)
                        y0 += 30
                    cv2.putText(vis, f"src {src_idx} -> out {out_idx} @ {args.target_fps:.0f}fps",
                                (10,y0), cv2.FONT_HERSHEY_SIMPLEX, 0.8, (255,255,255), 2)
                    cv2.imshow("Pose preview (normalized FPS)", vis)
                    if cv2.waitKey(1) & 0xFF == 27:  # ESC
                        break

                out_idx += 1
                kept += 1

            src_idx += 1  # always advance source index

    cap.release()
    if args.preview:
        cv2.destroyAllWindows()

    # write CSV
    df = pd.DataFrame(rows)
    df.to_csv(args.out_csv, index=False)

    elapsed = time.time() - t0
    eff_src_fps = (src_idx / elapsed) if elapsed > 0 else 0
    eff_out_fps = (kept / elapsed) if elapsed > 0 else 0

    if height_samples:
        print(f"Estimated standing height (approx, meters): {np.mean(height_samples):.3f}")
    else:
        print("Could not estimate height (no confident standing frames in the first window).")
    print(f"Saved landmarks: {args.out_csv}")
    if args.save_raw_dir:
        print(f"Saved raw frames to: {args.save_raw_dir}")
    if args.save_annotated_dir:
        print(f"Saved annotated frames to: {args.save_annotated_dir}")

    # Summary
    src_fps_str = f"{src_fps:.2f}" if src_fps > 0 else "unknown"
    print(f"[summary] source frames: {src_idx}, kept (normalized): {kept}")
    print(f"[summary] declared src FPS: {src_fps_str}, target FPS: {args.target_fps:.2f}")
    print(f"[summary] measured processing FPS: src ~{eff_src_fps:.1f}, out ~{eff_out_fps:.1f}")

if __name__ == "__main__":
    main()


# python .\frame_found.py `
#    --video .\Back_View\video\1.mp4 `
#   --model .\models\pose_landmarker_full.task `
#   --out_csv .\out\landmarks_2.csv `
#   --save_raw_dir .\out\frames_2 `
#   --save_stride 5 --preview