import sys
import traceback
try:
    import torch
    import fastai
    import numpy as np
    print('torch', torch.__version__)
    print('fastai', fastai.__version__)
    print('numpy', np.__version__)
    # Also print torch device info
    try:
        print('cuda available:', torch.cuda.is_available())
    except Exception as _:
        print('cuda available: unknown (error querying)')
except Exception:
    traceback.print_exc()
    sys.exit(1)
