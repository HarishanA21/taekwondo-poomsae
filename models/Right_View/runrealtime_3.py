import cv2
import numpy as np
import json
import os
from collections import deque
import mediapipe as mp
from tensorflow.keras.models import load_model

# ---------------- CONFIG ----------------
MODEL_PATH = "Right_View/models/Right_View_Model.h5"
LABEL_MAP_PATH = "Right_View/models/Right_View_Label.json"

T = 40              
STRIDE = 3          

# === ADAPTIVE THRESHOLDS ===
TARGET_THRESH = 0.40   # Low threshold for Expected Step (helps catch Step 14)
SKIP_THRESH   = 0.80   # High threshold for Skips

EXPECTED_SEQUENCE = [f"step{i}" for i in range(1, 22)]

# --------------- SETUP ---------------
print("Loading model...")
model = load_model(MODEL_PATH)
with open(LABEL_MAP_PATH, "r", encoding="utf-8") as f:
    maps = json.load(f)
id_to_label = {int(k): v for k, v in maps["id_to_label"].items()}

mp_pose = mp.solutions.pose
mp_drawing = mp.solutions.drawing_utils 
pose = mp_pose.Pose(model_complexity=1, smooth_landmarks=True, min_detection_confidence=0.5, min_tracking_confidence=0.5)

LHIP, RHIP = 23, 24
NOSE = 0
FEET = [27, 28, 29, 30, 31, 32]

def normalize_landmarks(landmarks):
    P = np.array([[lm.x, lm.y, lm.z] for lm in landmarks])
    root = (P[LHIP] + P[RHIP]) / 2.0
    P_center = P - root
    feet_pts = P[FEET]
    bottom = feet_pts[np.argmax(feet_pts[:, 1])]
    height = np.linalg.norm(P[NOSE] - bottom)
    if height < 1e-6: height = 1.0
    return (P_center / height).reshape(-1)

# --- UPDATED: CLEAN SEGMENT LOGIC (NO OVERLAPS) ---
def compress_segments_clean(centers, labels, min_frames=5):
    segments = []
    if not centers: return segments

    current_label, current_prob = labels[0]
    start_center = centers[0]
    probs = [current_prob]

    for i in range(1, len(centers)):
        lab, prob = labels[i]
        frame = centers[i]

        if lab == current_label:
            probs.append(prob)
        else:
            # End of previous segment
            end_center = centers[i-1]
            duration = len(probs) * STRIDE
            
            if duration >= min_frames:
                # RAW Start/End
                s_frame = start_center - T//2
                e_frame = end_center + T//2
                
                # CLEANUP: Ensure no overlap with previous segment
                if segments:
                    last_end = segments[-1]['end_frame']
                    if s_frame <= last_end:
                        s_frame = last_end + 1
                
                # Only add if valid duration remains
                if e_frame > s_frame:
                    segments.append({
                        "label": current_label,
                        "start_frame": s_frame,
                        "end_frame": e_frame,
                        "avg_prob": float(np.mean(probs))
                    })
            
            current_label = lab
            start_center = frame
            probs = [prob]

    # Final segment
    end_center = centers[-1]
    if len(probs) * STRIDE >= min_frames:
        s_frame = start_center - T//2
        e_frame = end_center + T//2
        if segments:
            last_end = segments[-1]['end_frame']
            if s_frame <= last_end:
                s_frame = last_end + 1
        
        if e_frame > s_frame:
            segments.append({
                "label": current_label,
                "start_frame": s_frame,
                "end_frame": e_frame,
                "avg_prob": float(np.mean(probs))
            })

    return [s for s in segments if s["avg_prob"] >= 0.50]

def analyze_sequence(segments):
    print("\n---------------- CLEAN TIMELINE (No Overlaps) ----------------")
    for s in segments:
        print(f"{s['label']:>8} | Frames: {s['start_frame']:4d} - {s['end_frame']:4d} | Conf: {int(s['avg_prob']*100)}%")

# ---------------- MAIN ----------------
def run_video(video_path):
    cap = cv2.VideoCapture(video_path)
    os.makedirs("frames", exist_ok=True)

    buffer = deque(maxlen=T)
    prediction_smooth = deque(maxlen=5) 
    frame_idx = 0
    
    # Data collectors for Timeline
    windows_centers = []
    windows_labels = []

    score = 4          
    stage_idx = 0       
    action_log = []     
    raw_debug_log = []  
    
    current_label = "..."
    current_prob = 0.0
    feedback_msg = "Start"
    feedback_color = (255, 255, 255)

    last_raw_label = None 
    last_saved_step = None 
    last_detected = None
    consecutive_count = 0
    STABILITY_REQ = 2 

    while True:
        ret, frame = cap.read()
        if not ret: break

        rgb = cv2.cvtColor(frame, cv2.COLOR_BGR2RGB)
        result = pose.process(rgb)

        if result.pose_landmarks:
            mp_drawing.draw_landmarks(frame, result.pose_landmarks, mp_pose.POSE_CONNECTIONS)
            feat = normalize_landmarks(result.pose_landmarks.landmark)
            buffer.append(feat)

            if len(buffer) == T and (frame_idx % STRIDE == 0):
                win = np.array(buffer)[None, ...]
                pred = model.predict(win, verbose=0)[0]
                
                prediction_smooth.append(pred)
                avg_pred = np.mean(prediction_smooth, axis=0)
                cls_id = int(np.argmax(avg_pred))
                prob = float(avg_pred[cls_id])
                label = id_to_label[cls_id]

                current_label = label
                current_prob = prob

                # --- 1. COLLECT TIMELINE DATA ---
                center_frame = frame_idx - T // 2
                windows_centers.append(center_frame)
                windows_labels.append((label, prob))

                # --- 2. STABILITY FILTER ---
                if label == last_detected:
                    consecutive_count += 1
                else:
                    last_detected = label
                    consecutive_count = 1

                if prob > 0.30 and label != last_raw_label and label not in ["neutral", "start"]:
                    raw_debug_log.append(f"{label} ({int(prob*100)}%)")
                    last_raw_label = label

                # --- 3. SCORING LOGIC ---
                if consecutive_count >= STABILITY_REQ and label not in ["neutral", "start"] and stage_idx < len(EXPECTED_SEQUENCE):
                    
                    expected_step = EXPECTED_SEQUENCE[stage_idx]
                    try:
                        det_idx = EXPECTED_SEQUENCE.index(label)
                    except:
                        det_idx = -1

                    # A. CORRECT
                    if label == expected_step:
                        if prob >= TARGET_THRESH:
                            if not action_log or action_log[-1] != f"Good: {label}":
                                action_log.append(f"Good: {label}")
                                feedback_msg = f"Good: {label}"
                                feedback_color = (0, 255, 0)
                                stage_idx += 1 
                                
                                if label != last_saved_step:
                                    img_name = f"Back_View/frames/{label}.jpg"
                                    cv2.imwrite(img_name, frame)
                                    print(f"📸 Saved image: {img_name}")
                                    last_saved_step = label

                    # B. SKIPPED (Strict)
                    elif det_idx > stage_idx:
                        if prob >= SKIP_THRESH:
                            if (det_idx - stage_idx) <= 2:
                                miss = det_idx - stage_idx
                                score -= (miss * 0.3)
                                action_log.append(f"Missed {miss} steps (-{miss*0.3})")
                                feedback_msg = "Missed Step!"
                                feedback_color = (0, 0, 255)
                                stage_idx = det_idx 
                            else:
                                if not action_log or "Wrong" not in action_log[-0.1]:
                                    score -= 1
                                    action_log.append(f"Wrong Order: {label} (-0.1)")
                                    feedback_msg = "Wrong Order"
                                    feedback_color = (0, 165, 255)

        # HUD
        cv2.rectangle(frame, (0,0), (420, 160), (0,0,0), -1) 
        cv2.putText(frame, f"SCORE: {score}/4", (10, 40), cv2.FONT_HERSHEY_SIMPLEX, 1.2, (255, 255, 0), 3)
        next_txt = EXPECTED_SEQUENCE[stage_idx] if stage_idx < len(EXPECTED_SEQUENCE) else "Done"
        cv2.putText(frame, f"Next: {next_txt}", (170, 30), cv2.FONT_HERSHEY_SIMPLEX, 0.9, (0, 255, 255), 2)
        cv2.putText(frame, f"See: {current_label} ({int(current_prob*100)}%)", (10, 110), cv2.FONT_HERSHEY_SIMPLEX, 1.0, (200, 200, 200), 2)
        cv2.putText(frame, feedback_msg, (10, 150), cv2.FONT_HERSHEY_SIMPLEX, 1.2, feedback_color, 3)
        

        frame = cv2.resize(frame, (900, 500))   # (width, height)
        cv2.imshow("Poomsae Scorer", frame)
        frame_idx += 1
        if cv2.waitKey(1) & 0xFF == ord('q'): break

    cap.release()
    cv2.destroyAllWindows()

    # ---------------- REPORT ----------------
    
    # Run the NEW Clean Timeline function
    segments = compress_segments_clean(windows_centers, windows_labels)
    analyze_sequence(segments)

    print("\n" + "="*50)
    print("             FINAL SCORE REPORT")
    print("="*50)
    print(f"Final Score: {score} / 21")
    if score == 21: print("Result: 🏆 PERFECT!")
    elif score >= 15: print("Result: 🥈 GOOD JOB")
    else: print("Result: 🥉 NEEDS PRACTICE")

    print("\n--- Scoring Log ---")
    for event in action_log:
        print(event)

    missing = [s for s in EXPECTED_SEQUENCE if s not in [l.split(": ")[1] for l in action_log if "Good" in l]]
    if missing: print(f"\n❌ Missed: {missing}")

if __name__ == "__main__":
    run_video("Right_View/video/1.mov")