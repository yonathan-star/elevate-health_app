Guide: Fine-tune a food classification model on Hugging Face
===========================================================

This document outlines a quick path to fine-tune a food classification model
on Hugging Face that your mobile app can consume via the proxy.

1) Collect and prepare a dataset
  - Use a directory structure: `dataset/train/<label>/*.jpg`, `dataset/valid/<label>/*.jpg`.
  - Aim for at least a few hundred images per class for reasonable accuracy.
  - Use consistent image sizes (or let the training pipeline resize).

2) Create a new Hugging Face repository
  - Go to https://huggingface.co/new and create a model repo (e.g. `myuser/food-detector`).

3) Use the `transformers` / `datasets` + `accelerate` training examples
  - For image classification, see examples like `google/vit` or `microsoft/resnet`.
  - A minimal Colab script:

```python
# pip install datasets transformers accelerate evaluate
from datasets import load_dataset
from transformers import AutoImageProcessor, AutoModelForImageClassification, TrainingArguments, Trainer

# load your images with datasets.load_dataset('imagefolder', data_dir='dataset')
# choose a base model: 'google/vit-base-patch16-224' or 'microsoft/resnet-50'
```

4) Train/validate and push to HF
  - After training, push model weights to your HF repo:
    `transformers-cli login` then `git lfs install` then push as usual.

5) Use the repo id in the app
  - Set `hfModel` in `lib/services/classifier_config.dart` to your `user/repo`.

Notes
-----
- For mobile inference speed, consider quantizing or exporting a smaller architecture.
- For on-device TFLite, convert the trained model to TensorFlow Lite and quantize.
- If you need help writing a Colab script, tell me your target model (ViT/ResNet) and I can provide a ready-to-run notebook.
