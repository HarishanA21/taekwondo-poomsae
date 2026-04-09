

import os
import glob
import json
import re
import numpy as np
import tensorflow as tf
from tensorflow.keras.models import Sequential
from tensorflow.keras.layers import LSTM, Dense, Dropout
from tensorflow.keras.callbacks import EarlyStopping, ModelCheckpoint
from sklearn.metrics import classification_report
import pandas as pd
import matplotlib.pyplot as plt

# ---------------------------------------
# CONFIG
# ---------------------------------------
DATASET_DIR = "Front_View/dataset"
MODEL_PATH = "Front_View/models/Front_View_Model.h5"
LABEL_MAP_PATH = "Front_View/models/Front_View_Label.json"
REPORT_DIR = "Front_View/reports"

VAL_VIDEO_IDS = [11, 12, 13]   # Validation set
TEST_VIDEO_IDS = [14, 15]      # Final test set

os.makedirs(REPORT_DIR, exist_ok=True)

# ---------------------------------------
# 1) LOAD & SPLIT DATA
# ---------------------------------------
X_train_list, y_train_list = [], []
X_val_list, y_val_list = [], []
X_test_list, y_test_list = [], []

print("\nLoading dataset...")

x_files = sorted(glob.glob(os.path.join(DATASET_DIR, "video*_X.npy")))

for x_path in x_files:
    filename = os.path.basename(x_path)
    video_id = int(re.search(r"video(\d+)_X.npy", filename).group(1))

    y_path = x_path.replace("_X.npy", "_y.npy")
    if not os.path.exists(y_path):
        print(f"⚠ Missing label file for {filename}")
        continue

    X_chunk = np.load(x_path)
    y_chunk = np.load(y_path)

    # Split
    if video_id in VAL_VIDEO_IDS:
        print(f"Video {video_id} → VALIDATION")
        X_val_list.append(X_chunk)
        y_val_list.append(y_chunk)

    elif video_id in TEST_VIDEO_IDS:
        print(f"Video {video_id} → TEST")
        X_test_list.append(X_chunk)
        y_test_list.append(y_chunk)

    else:
        print(f"Video {video_id} → TRAIN")
        X_train_list.append(X_chunk)
        y_train_list.append(y_chunk)

# Convert lists to numpy arrays
X_train = np.concatenate(X_train_list)
y_train_str = np.concatenate(y_train_list)

X_val = np.concatenate(X_val_list)
y_val_str = np.concatenate(y_val_list)

X_test = np.concatenate(X_test_list)
y_test_str = np.concatenate(y_test_list)

print("\nShapes:")
print("Train:", X_train.shape)
print("Val:", X_val.shape)
print("Test:", X_test.shape)

# ---------------------------------------
# 2) LABEL ENCODING
# ---------------------------------------
all_labels = np.unique(np.concatenate([y_train_str, y_val_str, y_test_str]))
classes = sorted(all_labels)

label_to_id = {lab: i for i, lab in enumerate(classes)}
id_to_label = {i: lab for lab, i in label_to_id.items()}

y_train = np.array([label_to_id[lab] for lab in y_train_str])
y_val   = np.array([label_to_id[lab] for lab in y_val_str])
y_test  = np.array([label_to_id[lab] for lab in y_test_str])

with open(LABEL_MAP_PATH, "w") as f:
    json.dump({"label_to_id": label_to_id, "id_to_label": id_to_label}, f, indent=2)

print("\nClasses:", classes)

# ---------------------------------------
# 3) MODEL ARCHITECTURE
# ---------------------------------------
N, sequence_length, feature_dim = X_train.shape

model = Sequential([
    LSTM(128, return_sequences=True, input_shape=(sequence_length, feature_dim)),
    Dropout(0.6),
    LSTM(128),
    Dropout(0.6),
    Dense(64, activation='relu'),
    Dense(len(classes), activation='softmax')
])

model.compile(optimizer="adam",
              loss="sparse_categorical_crossentropy",
              metrics=["accuracy"])

model.summary()

# ---------------------------------------
# 4) TRAINING
# ---------------------------------------
idx = np.random.permutation(len(X_train))
X_train, y_train = X_train[idx], y_train[idx]

callbacks = [
    EarlyStopping(monitor="val_loss", patience=15, restore_best_weights=True),
    ModelCheckpoint(MODEL_PATH, save_best_only=True, monitor="val_loss", verbose=1)
]

history = model.fit(
    X_train, y_train,
    validation_data=(X_val, y_val),
    epochs=150,
    batch_size=32,
    callbacks=callbacks
)

print("\nTraining complete! Model saved.")

# ---------------------------------------
# 5) TEST ACCURACY
# ---------------------------------------
test_loss, test_acc = model.evaluate(X_test, y_test)
print("\n==============================")
print("   FINAL TEST ACCURACY")
print("==============================")
print("Test Accuracy:", test_acc)
print("Test Loss:", test_loss)

# ---------------------------------------
# 6) PREDICTIONS
# ---------------------------------------
y_pred_train = np.argmax(model.predict(X_train), axis=1)
y_pred_test  = np.argmax(model.predict(X_test), axis=1)

# ---------------------------------------
# 7) CLASSIFICATION REPORTS
# ---------------------------------------
unique_train_labels = np.unique(y_train)

rpt_tr = classification_report(
    y_train,
    y_pred_train,
    labels=unique_train_labels,
    target_names=[classes[i] for i in unique_train_labels],
    output_dict=True,
    zero_division=0
)

unique_test_labels = np.unique(y_test)

rpt_te = classification_report(
    y_test,
    y_pred_test,
    labels=unique_test_labels,
    target_names=[classes[i] for i in unique_test_labels],
    output_dict=True,
    zero_division=0
)

pd.DataFrame(rpt_tr).to_csv(os.path.join(REPORT_DIR, "train_classification_report.csv"))
pd.DataFrame(rpt_te).to_csv(os.path.join(REPORT_DIR, "test_classification_report.csv"))

with open(os.path.join(REPORT_DIR, "train_classification_report.json"), "w") as f:
    json.dump(rpt_tr, f, indent=2)

with open(os.path.join(REPORT_DIR, "test_classification_report.json"), "w") as f:
    json.dump(rpt_te, f, indent=2)

print("\nSaved classification reports.")

# ---------------------------------------
# 8) PER-CLASS ACCURACY
# ---------------------------------------
print("\n==============================")
print("     PER-CLASS ACCURACY")
print("==============================")

per_class_acc = {}
for i, cls in enumerate(classes):
    idx = np.where(y_test == i)[0]
    if len(idx) > 0:
        acc = np.mean(y_pred_test[idx] == i)
        per_class_acc[cls] = acc
        print(f"{cls}: {acc:.3f}")

with open(os.path.join(REPORT_DIR, "per_class_accuracy.json"), "w") as f:
    json.dump(per_class_acc, f, indent=2)

# ---------------------------------------
# 9) PLOTS
# ---------------------------------------
plt.figure()
plt.plot(history.history["accuracy"], label="Train Acc")
plt.plot(history.history["val_accuracy"], label="Val Acc")
plt.axhline(y=test_acc, color="gray", linestyle="--", label=f"Test Acc: {test_acc:.3f}")
plt.title("Accuracy Curve")
plt.legend()
plt.savefig(os.path.join(REPORT_DIR, "accuracy_curve.png"))
plt.close()

plt.figure()
plt.plot(history.history["loss"], label="Train Loss")
plt.plot(history.history["val_loss"], label="Val Loss")
plt.axhline(y=test_loss, color="gray", linestyle="--", label=f"Test Loss: {test_loss:.3f}")
plt.title("Loss Curve")
plt.legend()
plt.savefig(os.path.join(REPORT_DIR, "loss_curve.png"))
plt.close()

print("\nSaved accuracy and loss plots.")
print("\n🎉 ALL DONE — TRAIN, VAL, TEST, REPORTS, PLOTS 🎉")

