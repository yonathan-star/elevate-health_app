"""Execute code cells from a notebook sequentially and stop on first error.

This is a small helper used for debugging notebooks by running each code
cell in order in a shared globals context. It intentionally stops on the
first failing cell and writes a short `runner_error.log` for inspection.

Usage: python notebook_cell_runner.py <notebook.ipynb>

"""
from pathlib import Path
import sys
import traceback

try:
    import nbformat
except Exception:
    print('nbformat not installed. Install with: pip install nbformat')
    sys.exit(2)

if len(sys.argv) < 2:
    print('Usage: python notebook_cell_runner.py <notebook.ipynb>')
    sys.exit(2)

nb_path = Path(sys.argv[1])
if not nb_path.exists():
    print(f'Notebook not found: {nb_path}')
    sys.exit(2)

nb = nbformat.read(nb_path, as_version=4)

results = []
ctx = {}

for i, cell in enumerate(nb.cells):
    if cell.get('cell_type') != 'code':
        results.append((i, 'markdown', None))
        continue
    src = cell.get('source', '')
    try:
        exec(compile(src, f'<cell {i}>', 'exec'), ctx)
        results.append((i, 'ok', None))
    except Exception:
        tb = traceback.format_exc()
        src_preview = src if isinstance(src, str) else '\n'.join(src)
        print('\n--- FAILED CELL ---')
        print(f'Cell index: {i}')
        print('--- Cell source ---')
        print(src_preview)
        print('--- End cell source ---')
        print('\n--- Traceback ---')
        print(tb)
        try:
            with open('runner_error.log', 'w', encoding='utf-8') as f:
                f.write(f'Cell index: {i}\n')
                f.write('--- Cell source ---\n')
                f.write(src_preview + '\n')
                f.write('--- Traceback ---\n')
                f.write(tb)
        except Exception:
            pass
        results.append((i, 'error', tb))
        break

for r in results:
    i, status, tb = r
    if status == 'ok':
        print(f'Cell {i}: OK')
    elif status == 'markdown':
        print(f'Cell {i}: Markdown (skipped)')
    else:
        print(f'Cell {i}: ERROR')
        print(tb)

if any(r[1] == 'error' for r in results):
    sys.exit(1)
else:
    sys.exit(0)

import nbformat
from nbformat import read
import sys
from pathlib import Path
import traceback

nb_path = Path(r"c:/Users/Yon/Downloads/elevate-health/snap-n-eat-20251016T232433Z-1-001/snap-n-eat/src/notebooks/ResNeXt.ipynb")
nb = nbformat.read(nb_path, as_version=4)

results = []
# create a globals context for execution
ctx = {}

# Run cells sequentially and stop at first error to make debugging easier
for i, cell in enumerate(nb.cells):
    if cell.cell_type != 'code':
        results.append((i, 'markdown', None))
        continue
    src = cell.source
    try:
        exec(compile(src, f'<cell {i}>', 'exec'), ctx)
        results.append((i, 'ok', None))
    except Exception:
        tb = traceback.format_exc()
        # include the cell source in the error report to aid debugging
        src_preview = src if isinstance(src, str) else '\n'.join(src)
        print('\n--- FAILED CELL ---')
        print(f'Cell index: {i}')
        print('--- Cell source ---')
        print(src_preview)
        print('--- End cell source ---')
        print('\n--- Traceback ---')
        print(tb)

        # write a short log for external inspection
        try:
            with open('runner_error.log', 'w', encoding='utf-8') as f:
                f.write(f'Cell index: {i}\n')
                f.write('--- Cell source ---\n')
                f.write(src_preview + '\n')
                f.write('--- Traceback ---\n')
                f.write(tb)
        except Exception:
            pass

        results.append((i, 'error', tb))
        break

for r in results:
    i, status, tb = r
    if status == 'ok':
        print(f'Cell {i}: OK')
    elif status == 'markdown':
        print(f'Cell {i}: Markdown (skipped)')
    else:
        print(f'Cell {i}: ERROR')
        print(tb)

# exit with non-zero if any errors
if any(r[1]=='error' for r in results):
    sys.exit(1)
else:
    sys.exit(0)
