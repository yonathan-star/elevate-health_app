"""Clean, Windows-safe training runner for Food-101-style data.

Searches for the dataset, builds FastAI DataLoaders (num_workers=0 on
Windows), selects a torchvision ResNeXt/resnet backbone, runs a short
fine-tune (default 1 epoch), and saves an exported model `export.pkl`.

Usage: python run_training_clean.py
"""

from pathlib import Path
import sys
import os
import logging
import argparse

import fastai.vision.all as fa
import torchvision.models as tv


LOG_FILE = Path(__file__).resolve().parent / 'run_training_clean.log'
LOG_FILE.parent.mkdir(parents=True, exist_ok=True)
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s %(levelname)s %(message)s',
    handlers=[
        logging.FileHandler(str(LOG_FILE), mode='w', encoding='utf-8'),
        logging.StreamHandler(sys.stdout),
    ],
)
log = logging.getLogger('run_training_clean')


def find_data_path(candidates):
    for p in (Path(x) for x in candidates):
        log.info('Checking candidate: %s', p)
        if p.exists():
            log.info('Found DATA_PATH: %s', p)
            return p
    raise FileNotFoundError(f'No dataset found among candidates: {candidates}')


def num_workers_default():
    # Keep 0 on Windows to avoid multiprocessing spawn issues for quick runs
    if os.name == 'nt':
        return 0
    return int(os.environ.get('FASTAI_NUM_WORKERS', '4'))


def select_arch():
    for name in ('resnext101_32x8d', 'resnext50_32x4d', 'resnet18'):
        arch = getattr(tv, name, None)
        if arch is not None:
            log.info('Selected architecture: %s', name)
            return arch
    raise RuntimeError('No suitable torchvision architecture found')


def build_dls(DATA_PATH, bs, sz, num_workers):
    dblock = fa.DataBlock(
        blocks=(fa.ImageBlock, fa.CategoryBlock),
        get_items=fa.get_image_files,
        splitter=fa.RandomSplitter(valid_pct=0.2, seed=42),
        get_y=fa.parent_label,
        item_tfms=fa.Resize(sz),
        batch_tfms=fa.aug_transforms(),
    )
    return dblock.dataloaders(DATA_PATH, bs=bs, num_workers=num_workers)


def main(argv=None):
    p = argparse.ArgumentParser(description='Run a short FastAI training on Food-101 images')
    p.add_argument('--epochs', type=int, default=1)
    p.add_argument('--bs', type=int, default=32)
    p.add_argument('--sz', type=int, default=224)
    args = p.parse_args(argv)

    # Candidate dataset locations (absolute and relative)
    candidates = [
        Path.cwd() / 'food41-002 (1)' / 'images',
        Path.cwd() / 'food41-002' / 'images',
        Path.cwd() / 'food41-002 (1)',
        Path.cwd() / 'food41-002',
    ]

    DATA_PATH = find_data_path(candidates)
    nw = num_workers_default()
    log.info('Building DataLoaders (bs=%s, sz=%s, num_workers=%s)', args.bs, args.sz, nw)
    dls = build_dls(DATA_PATH, bs=args.bs, sz=args.sz, num_workers=nw)
    log.info('DataLoaders ready: train_batches=%s valid_batches=%s vocab=%s', len(dls.train), len(dls.valid), len(dls.vocab))

    arch = select_arch()
    learn = fa.vision_learner(dls, arch, metrics=fa.accuracy)
    log.info('Starting fine_tune for %s epoch(s)', args.epochs)
    learn.fine_tune(args.epochs)

    log.info('Saving checkpoint and export.pkl')
    learn.save('better_model')
    learn.export('export.pkl')
    log.info('Saved artifacts: better_model + export.pkl')

    # Quick smoke predict on first validation item
    try:
        img = dls.valid_ds[0][0]
        pred = learn.predict(img)
        log.info('Smoke predict result: %s', pred)
    except Exception:
        log.exception('Smoke predict failed (non-fatal)')


if __name__ == '__main__':
    # Windows multiprocessing safety
    try:
        import multiprocessing
        multiprocessing.freeze_support()
    except Exception:
        pass
    main()
