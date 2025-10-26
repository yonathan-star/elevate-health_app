import os
import shutil

DATASET_DIR = "dataset"

# Get all folder names (lowercase, underscores)
folders = [f for f in os.listdir(DATASET_DIR) if os.path.isdir(os.path.join(DATASET_DIR, f))]

# Track seen folder names
seen = set()
duplicates = []

for folder in folders:
    normalized = folder.lower().replace(" ", "_")
    if normalized in seen:
        duplicates.append(folder)
    else:
        seen.add(normalized)

# Delete duplicate folders
for folder in duplicates:
    folder_path = os.path.join(DATASET_DIR, folder)
    print(f"Deleting duplicate folder: {folder_path}")
    shutil.rmtree(folder_path)

if not duplicates:
    print("No duplicate folders found.")
else:
    print("Duplicate folders deleted.")
