from pathlib import Path
p = Path(r"c:\Users\Yon\Downloads\elevate-health\lib\screens\friends_screen.dart")
s = p.read_text(encoding='utf-8').splitlines()
paren = 0
brace = 0
brack = 0
for i, line in enumerate(s, start=1):
    for ch in line:
        if ch == '(':
            paren += 1
        elif ch == ')':
            paren -= 1
        elif ch == '{':
            brace += 1
        elif ch == '}':
            brace -= 1
        elif ch == '[':
            brack += 1
        elif ch == ']':
            brack -= 1
    if paren < 0 or brace < 0 or brack < 0:
        print(f"Negative balance at line {i}: paren={paren}, brace={brace}, brack={brack}")
        break
else:
    print(f"End balances: paren={paren}, brace={brace}, brack={brack}")

# Show nearby context where paren is highest (most opens) to inspect
maxp = 0
maxi = 0
pcount = 0
for i, line in enumerate(s, start=1):
    pcount += line.count('(') - line.count(')')
    if pcount > maxp:
        maxp = pcount
        maxi = i
print(f"max open parens {maxp} at line {maxi}")
start = max(1, maxi - 6)
end = min(len(s), maxi + 6)
for ln in range(start, end + 1):
    print(f"{ln:4d}: {s[ln-1]}")
