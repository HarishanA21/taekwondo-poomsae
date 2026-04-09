import os
import glob
import json
import re
import numpy as np
import tensorflow as tf
from tensorflow.keras.models import Sequential
from tensorflow.keras.layers import LSTM, Dense, Dropout
from tensorflow.keras.callbacks import EarlyStopping, ModelCheckpoint

# ============= CONFIG =============
DATASET_DIR = "Right_View/dataset"
MODEL_PATH = "Right_View/models/Right_View_Model.h5"
LABEL_MAP_PATH = "Right_View/models/Right_View_Label.json"

# Define which videos go to validation (Test set)
# We will use the last few videos for testing to ensure the model generalizes to new people.
VAL_VIDEO_IDS = [11, 12, 13, ] 

# ============= 1) LOAD & SPLIT DATA =============
X_train_list, y_train_list = [], []
X_val_list, y_val_list = [], []

print("Loading dataset files...")

# Find all X files
x_files = sorted(glob.glob(os.path.join(DATASET_DIR, "video*_X.npy")))

for x_path in x_files:
    # Extract Video ID from filename (e.g., "dataset\video14_X.npy" -> 14)
    filename = os.path.basename(x_path)
    video_id_match = re.search(r'video(\d+)_X.npy', filename)
    
    if not video_id_match:
        continue
        
    video_id = int(video_id_match.group(1))
    y_path = x_path.replace("_X.npy", "_y.npy")

    if not os.path.exists(y_path):
        print(f"⚠️  Missing y file for {filename}")
        continue

    # Load arrays
    X_chunk = np.load(x_path)
    y_chunk = np.load(y_path)

    # Assign to Train or Val bucket
    if video_id in VAL_VIDEO_IDS:
        print(f"   Example: Video {video_id} -> VALIDATION ({len(y_chunk)} samples)")
        X_val_list.append(X_chunk)
        y_val_list.append(y_chunk)
    else:
        print(f"   Example: Video {video_id} -> TRAINING ({len(y_chunk)} samples)")
        X_train_list.append(X_chunk)
        y_train_list.append(y_chunk)

# Concatenate lists
if not X_train_list or not X_val_list:
    raise ValueError("❌ Missing data! Make sure you have videos 1-16 for Train and 17-20 for Val.")

X_train = np.concatenate(X_train_list, axis=0)
y_train_str = np.concatenate(y_train_list, axis=0)

X_val = np.concatenate(X_val_list, axis=0)
y_val_str = np.concatenate(y_val_list, axis=0)

print(f"\nTotal Training Samples: {X_train.shape[0]}")
print(f"Total Validation Samples: {X_val.shape[0]}")

# ============= 2) ENCODE LABELS =============
# combine both to find all unique classes
all_labels = np.unique(np.concatenate([y_train_str, y_val_str]))
classes = sorted(all_labels)

label_to_id = {lab: i for i, lab in enumerate(classes)}
id_to_label = {i: lab for lab, i in label_to_id.items()}

print("\nClasses detected:", classes)
print(f"Num classes: {len(classes)}")

# Convert strings to integers
y_train = np.array([label_to_id[lab] for lab in y_train_str], dtype=np.int64)
y_val = np.array([label_to_id[lab] for lab in y_val_str], dtype=np.int64)

# Save mapping
with open(LABEL_MAP_PATH, "w", encoding="utf-8") as f:
    json.dump({"label_to_id": label_to_id, "id_to_label": id_to_label}, f, indent=2)
print(f"Saved label map to {LABEL_MAP_PATH}")

# ============= 3) MODEL ARCHITECTURE =============
N, sequence_length, feature_dim = X_train.shape

model = Sequential()
model.add(LSTM(128, return_sequences=True, input_shape=(sequence_length, feature_dim)))
model.add(Dropout(0.7)) # Reduced slightly to learn faster
model.add(LSTM(128))
model.add(Dropout(0.7))
model.add(Dense(64, activation='relu'))
model.add(Dense(len(classes), activation='softmax'))

model.compile(optimizer="adam",
              loss="sparse_categorical_crossentropy",
              metrics=["accuracy"])

model.summary()

# ============= 4) TRAINING =============
# We can shuffle training data internally now that it's safely separated from validation
idx = np.random.permutation(len(X_train))
X_train = X_train[idx]
y_train = y_train[idx]

callbacks = [
    EarlyStopping(monitor="val_loss", patience=15, restore_best_weights=True),
    ModelCheckpoint(MODEL_PATH, monitor="val_loss", save_best_only=True, verbose=1)
]

print("\nStarting training...")
history = model.fit(
    X_train, y_train,
    validation_data=(X_val, y_val),
    epochs=150,      # Increased epochs since we have patience
    batch_size=32,   # Standard batch size
    callbacks=callbacks
)

print(f"\n✅ Training finished. Model saved to {MODEL_PATH}")