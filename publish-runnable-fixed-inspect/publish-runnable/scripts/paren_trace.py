from pathlib import Path
p=Path(r"c:\Users\Yon\Downloads\elevate-health\lib\screens\friends_screen.dart")
s=p.read_text(encoding='utf-8')
stack=[]
pairs={'(':')','[':']','{':'}'}
closers={v:k for k,v in pairs.items()}
for lineno,line in enumerate(s.splitlines(),start=1):
    for col,ch in enumerate(line, start=1):
        if ch in pairs:
            stack.append((ch,lineno,col))
            #print(f"push {ch} at {lineno}:{col}")
        elif ch in closers:
            if stack and stack[-1][0]==closers[ch]:
                opener=stack.pop()
                #print(f"pop {opener[0]} at {opener[1]}:{opener[2]} for closer {ch} at {lineno}:{col}")
            else:
                print(f"MISMATCH: closer {ch} at {lineno}:{col} does not match stack top {stack[-1] if stack else None}")
                print('current stack:')
                for item in stack[-8:]:
                    print(' ',item)
                print('line:',lineno, line)
                raise SystemExit

if stack:
    print('UNMATCHED OPENERS:')
    for item in stack:
        print(item)
else:
    print('ALL MATCHED')
