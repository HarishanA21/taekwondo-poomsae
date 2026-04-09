import numpy as np
import pandas as pd
import os
 
 # deep learning model.
 
# ============= CONFIG =============
T = 40  
LHIP, RHIP = 23, 24
NOSE = 0
FEET = [27, 28, 29, 30, 31, 32]

# NORMALIZE 
# Crucial step. It normalizes the skeleton by moving the 0,0,0 un-centered coordinate to the center of the hips.
#  Then it divides all coordinates by the person's height. This means your model will work perfectly for both a tall adult and a small child, 
# or whether they are close or far from the camera!

def normalize_frame(df_frame):
    df_frame = df_frame.sort_values("landmark_id")
    P = df_frame[["world_x", "world_y", "world_z"]].to_numpy()
    
    # Center at Hips
    root = (P[LHIP] + P[RHIP]) / 2.0
    P_centered = P - root
    
    # Scale by Height
    feet_pts = P[FEET]
    bottom = feet_pts[np.argmax(feet_pts[:, 1])]
    nose = P[NOSE]
    height = np.linalg.norm(nose - bottom)
    if height < 1e-6: height = 1.0
    
    return (P_centered / height).reshape(-1)



# NOISE AUGMENTATION 
def add_noise(data_seq, noise_factor=0.02):
    noise = np.random.normal(0, noise_factor, data_seq.shape)
    return data_seq + noise

# PROCESS VIDEO 
# sliding windows of length 40 frames
def process_video(video_id, landmarks_file, labels_file, save_dir):
    if not os.path.exists(landmarks_file) or not os.path.exists(labels_file):
        print(f"⚠️  Skipping Video {video_id}: Files not found.")
        return

    print(f"Processing Video {video_id}...")

    landmarks_df = pd.read_csv(landmarks_file)
    labels_df = pd.read_csv(labels_file)

    # 1. Pre-process frames
    frame_features = {}
    for frame_id, df_frame in landmarks_df.groupby("frame"):
        frame_features[frame_id] = normalize_frame(df_frame)

    X_list, y_list = [], []

    # 2. Extract Windows based on YOUR CORRECT LABELS
    for _, row in labels_df.iterrows():
        label = str(row["label"]).strip() # Step1, Step2, Neutral...
        start_f = int(row["start_frame"])
        end_f = int(row["end_frame"])
        
        # Less data for neutral, more for steps
        if label == "neutral":
            augment_stride = 4
        else:
            augment_stride = 2 
            
        for window_start in range(start_f, end_f - T + 1, augment_stride):
            window_end = window_start + T
            
            seq = []
            valid_window = True
            
            for k in range(window_start, window_end):
                if k in frame_features:
                    seq.append(frame_features[k])
                else:
                    valid_window = False
                    break
            
            if valid_window:
                base_seq = np.array(seq)
                
                # --- DATA AUGMENTATION (The Secret to Accuracy) ---
                # 1. Original
                X_list.append(base_seq)
                y_list.append(label)
                
                # 2. Noisy Version (Simulate camera shake/bad detection)
                X_list.append(add_noise(base_seq, noise_factor=0.015))
                y_list.append(label)
                
                # 3. Extra Noisy
                X_list.append(add_noise(base_seq, noise_factor=0.03))
                y_list.append(label)

    if len(X_list) == 0:
        print(f"⚠️  Video {video_id}: No valid windows.")
        return

    X = np.stack(X_list, axis=0)
    y = np.array(y_list)

    np.save(os.path.join(save_dir, f"video{video_id}_X.npy"), X)
    np.save(os.path.join(save_dir, f"video{video_id}_y.npy"), y)
    print(f"✅  Video {video_id}: Saved {len(y)} samples.")



#  windows as .npy files.

if __name__ == "__main__":
    DATASET_DIR = "dataset"
    os.makedirs(DATASET_DIR, exist_ok=True)

    # UPDATE TO 20
    TOTAL_VIDEOS = 14
    
    for i in range(1, TOTAL_VIDEOS + 1):
        l_path = f"out/landmarks_{i}.csv"
        lbl_path = f"data/labels_{i}.csv" # Reading your CORRECT files
        process_video(i, l_path, lbl_path, DATASET_DIR)