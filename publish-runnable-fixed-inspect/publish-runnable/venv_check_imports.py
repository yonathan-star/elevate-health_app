import sys
print('PYTHON:', sys.executable)
try:
    import torch
    import torchvision
    import fastai
    print('torch', torch.__version__)
    print('torchvision', torchvision.__version__)
    print('fastai', fastai.__version__)
    from torchvision.models.utils import load_state_dict_from_url
    print('ok load_state_dict_from_url')
except Exception as e:
    print('ERROR', type(e).__name__, e)
    raise
