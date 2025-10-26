"""Quick FastAI training runner (minimal, defensive).

This script is intentionally minimal. It locates a local Food-101-like
dataset (images arranged in class-named subfolders), builds FastAI
DataLoaders, runs a single-epoch fine_tune, and exports `export.pkl`.
Dependencies are imported lazily and the script exits with a helpful
message if fastai/torch/torchvision are not installed.
"""

from pathlib import Path
import sys
import logging

LOG_FILE = Path(__file__).resolve().parent / 'run_training.log'
LOG_FILE.parent.mkdir(parents=True, exist_ok=True)
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s %(levelname)s %(message)s',
    handlers=[
        logging.FileHandler(str(LOG_FILE), mode='w', encoding='utf-8'),
        logging.StreamHandler(sys.stdout),
    ],
)
log = logging.getLogger('run_training')


def find_data_path():
    candidates = [
        Path.cwd() / 'food41-002 (1)' / 'images',
        Path.cwd() / 'food41-002' / 'images',
        Path(r"c:/Users/Yon/Downloads/elevate-health/food41-002 (1)/images"),
        Path(r"c:/Users/Yon/Downloads/elevate-health/food41-002/images"),
    ]
    for p in candidates:
        if p.exists():
            return p
    return None


def main():
    data_path = find_data_path()
    if data_path is None:
        log.error('No dataset found in expected locations; checked candidates.')
        sys.exit(2)

    try:
        import fastai.vision.all as fa
        import torchvision.models as tv
    except Exception:
        log.exception('Missing dependencies: fastai/torch/torchvision not available')
        print('Please install fastai, torch and torchvision in this Python environment.')
        sys.exit(1)

    dblock = fa.DataBlock(
        blocks=(fa.ImageBlock, fa.CategoryBlock),
        get_items=fa.get_image_files,
        splitter=fa.RandomSplitter(valid_pct=0.2, seed=42),
        get_y=fa.parent_label,
        item_tfms=fa.Resize(224),
        batch_tfms=fa.aug_transforms(),
    )

    dls = dblock.dataloaders(data_path, bs=32)
    arch = getattr(tv, 'resnet18')
    learn = fa.vision_learner(dls, arch, metrics=fa.accuracy)
    learn.fine_tune(1)
    learn.export('export.pkl')
    log.info('Training complete and export.pkl written.')


if __name__ == '__main__':
    try:
        import multiprocessing
        multiprocessing.freeze_support()
    except Exception:
        pass
    main()
