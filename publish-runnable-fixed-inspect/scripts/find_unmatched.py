from pathlib import Path
p=Path(r"c:\Users\Yon\Downloads\elevate-health\lib\screens\friends_screen.dart")
s=p.read_text(encoding='utf-8')
stack=[]
pairs={'(':')','[':']','{':'}'}
openers=set(pairs.keys())
closers={v:k for k,v in pairs.items()}
for lineno,line in enumerate(s.splitlines(),start=1):
    for col,ch in enumerate(line, start=1):
        if ch in openers:
            stack.append((ch,lineno,col))
        elif ch in closers:
            if stack and stack[-1][0]==closers[ch]:
                stack.pop()
            else:
                print(f"Unmatched closer {ch} at {lineno}:{col}")
if stack:
    print('Unmatched openers:')
    for ch,ln,col in stack:
        print(f"  {ch} at {ln}:{col}")
else:
    print('All matched')
