"""Find a code snippet in a notebook's code cells.

Usage: python find_nb_strings.py <notebook.ipynb> [needle]
"""
from pathlib import Path
import sys

try:
    import nbformat
except Exception:
    print('nbformat not installed. Install with: pip install nbformat')
    sys.exit(2)

if len(sys.argv) < 2:
    print('Usage: python find_nb_strings.py <notebook.ipynb> [needle]')
    sys.exit(2)

nb_path = Path(sys.argv[1])
if not nb_path.exists():
    print(f'Notebook not found: {nb_path}')
    sys.exit(2)

needle = sys.argv[2] if len(sys.argv) > 2 else "probs[i].argsort()[-k:][::-1]"
nb = nbformat.read(nb_path, as_version=4)

for i, cell in enumerate(nb.cells):
    if cell.get('cell_type') == 'code' and needle in cell.get('source', ''):
        print('FOUND in cell', i, 'id=', cell.get('id'))
        print(cell.get('source'))
        break
else:
    print('Not found')
    if cell.get('cell_type') == 'code' and needle in cell.get('source', ''):
