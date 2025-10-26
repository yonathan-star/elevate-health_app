"""Fast smoke training suited for CPU: small model, small images, limited items.

This script runs a very short training loop intended to verify the
end-to-end pipeline (dataloader -> learner -> one epoch) quickly on CPU.

Usage: python run_training_smoke.py
"""

from pathlib import Path
import sys
import os
import logging
import argparse

import fastai.vision.all as fa
import torchvision.models as tv

LOG_FILE = Path(__file__).resolve().parent / 'run_training_smoke.log'
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s %(levelname)s %(message)s',
    handlers=[
        logging.FileHandler(str(LOG_FILE), mode='w', encoding='utf-8'),
        logging.StreamHandler(sys.stdout),
    ],
)
log = logging.getLogger('run_training_smoke')


def find_data_path(candidates):
    for p in (Path(x) for x in candidates):
        if p.exists():
            return p
    raise FileNotFoundError(candidates)


def build_dls(DATA_PATH, bs, sz, max_items):
    items = list(fa.get_image_files(DATA_PATH))
    if max_items is not None:
        items = items[:int(max_items)]
    log.info('Using %d items for smoke run', len(items))

    dblock = fa.DataBlock(
        blocks=(fa.ImageBlock, fa.CategoryBlock),
        get_items=lambda p: items,
        splitter=fa.RandomSplitter(valid_pct=0.2, seed=42),
        get_y=fa.parent_label,
        item_tfms=fa.Resize(sz),
    )
    return dblock.dataloaders(DATA_PATH, bs=bs, num_workers=0)


def main(argv=None):
    p = argparse.ArgumentParser()
    p.add_argument('--epochs', type=int, default=1)
    p.add_argument('--bs', type=int, default=8)
    p.add_argument('--sz', type=int, default=64)
    p.add_argument('--max-items', type=int, default=2000)
    args = p.parse_args(argv)

    candidates = [
        Path.cwd() / 'food41-002 (1)' / 'images',
        Path.cwd() / 'food41-002' / 'images',
        Path.cwd() / 'food41-002 (1)',
        Path.cwd() / 'food41-002',
    ]
    DATA_PATH = find_data_path(candidates)
    log.info('DATA_PATH: %s', DATA_PATH)

    dls = build_dls(DATA_PATH, bs=args.bs, sz=args.sz, max_items=args.max_items)
    log.info('dls: train_batches=%s valid_batches=%s vocab=%s', len(dls.train), len(dls.valid), len(dls.vocab))

    arch = getattr(tv, 'resnet18')
    learn = fa.vision_learner(dls, arch, metrics=fa.accuracy)
    log.info('Running fine_tune for %s epoch(s)', args.epochs)
    learn.fine_tune(args.epochs)

    learn.save('better_model_smoke')
    learn.export('export_smoke.pkl')
    log.info('Saved better_model_smoke and export_smoke.pkl')


if __name__ == '__main__':
    main()
