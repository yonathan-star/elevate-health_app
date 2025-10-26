from pathlib import Path
p = Path(r"c:\Users\Yon\Downloads\elevate-health\lib\screens\friends_screen.dart")
lines = p.read_text(encoding='utf-8').splitlines()
paren = 0
for i, line in enumerate(lines, start=1):
    paren += line.count('(') - line.count(')')
    if i % 10 == 0 or line.strip().startswith('return') or line.strip().startswith('class') or line.strip().startswith('Widget'):
        print(f"{i:4d} paren={paren:3d}: {line.rstrip()}")

print('\nFinal paren balance:', paren)
# show region around last nonzero
last_nonzero = None
pcount = 0
for i, line in enumerate(lines, start=1):
    pcount += line.count('(') - line.count(')')
    if pcount != 0:
        last_nonzero = i
if last_nonzero:
    start = max(1, last_nonzero-6)
    end = min(len(lines), last_nonzero+6)
    print(f"\nContext around last nonzero at line {last_nonzero}:\n")
    for ln in range(start, end+1):
        print(f"{ln:4d}: {lines[ln-1]}")
else:
    print('All balanced')
