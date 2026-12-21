"""Flatten two UIA tree JSON dumps into path-indexed rows and diff them."""
import json, sys
sys.stdout.reconfigure(encoding="utf-8")

def flat(node, path="0", out=None):
    out = [] if out is None else out
    # .NET reports Rect.Empty (+inf,+inf,-inf,-inf) where the COM API returns a zero RECT.
    rect = ",".join(str(int(v)) if abs(v) != float("inf") else "0" for v in node["rect"])
    rid = ",".join(str(v) for v in (node.get("runtimeId") or []))
    out.append((path, node["controlType"], node["name"], node["automationId"], node["className"], rect, rid))
    for i, c in enumerate(node.get("children") or []):
        flat(c, f"{path}.{i}", out)
    return out

def load(p):
    text = open(p, encoding="utf-8-sig").read()
    if "JSON-BEGIN" in text:
        text = text.split("JSON-BEGIN", 1)[1].split("JSON-END", 1)[0]
    return json.loads(text)

a, b = flat(load(sys.argv[1])), flat(load(sys.argv[2]))
print(f"moonuia nodes: {len(a)}  System.Windows.Automation nodes: {len(b)}")
same = sum(1 for x, y in zip(a, b) if x == y)
print(f"identical rows (path,type,name,aid,class,rect,runtimeId): {same}/{max(len(a), len(b))}")
for x, y in zip(a, b):
    if x != y:
        print("DIFF moonuia:", x); print("     .NET   :", y)
for x in a[len(b):]: print("ONLY moonuia:", x)
for y in b[len(a):]: print("ONLY .NET  :", y)
