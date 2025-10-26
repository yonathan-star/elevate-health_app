"""Quick test: build FastAI DataLoaders with num_workers=0 and print counts.
Run with the project's Python to validate DataLoaders creation on Windows.
"""
from pathlib import Path
import sys

def find_data_path():
    candidates = [
        Path(r"c:/Users/Yon/Downloads/elevate-health/food41-002 (1)/images"),
        Path(r"c:/Users/Yon/Downloads/elevate-health/food41-002/images"),
    ]
    for p in candidates:
        if p.exists():
            return p
    return None


def main():
    DATA_PATH = find_data_path()
    if DATA_PATH is None:
        print('DATA_PATH not found. Checked candidates.')
        sys.exit(2)

    print('Using DATA_PATH:', DATA_PATH)

    try:
        import fastai.vision.all as fa
    except Exception as e:
        print('Import error:', e)
        sys.exit(1)

    dblock = fa.DataBlock(
        blocks=(fa.ImageBlock, fa.CategoryBlock),
        get_items=fa.get_image_files,
        splitter=fa.RandomSplitter(valid_pct=0.2, seed=42),
        get_y=fa.parent_label,
        item_tfms=fa.Resize(224),
        batch_tfms=fa.aug_transforms()
    )

    # Force single-process dataloading for Windows tests
    dls = dblock.dataloaders(DATA_PATH, bs=16, num_workers=0)
    print('DataLoaders created: train batches:', len(dls.train), 'valid batches:', len(dls.valid), 'vocab size:', len(dls.vocab))


if __name__ == '__main__':
    main()
