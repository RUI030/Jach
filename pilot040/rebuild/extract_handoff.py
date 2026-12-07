"""Split the handoff (handoff-full.md, git-ignored) into rebuild/<task>/: spec.md, seed files, acceptance.md (git-ignored).
Usage: python extract_handoff.py PATH/handoff-full.md"""
import pathlib, re, sys

HERE = pathlib.Path(__file__).parent
text = pathlib.Path(sys.argv[1]).read_text()
names = re.findall(r"^\| \d+ \| \[(\w+)\]", text, re.M)
for i, name in enumerate(names):
    start = re.search(rf"^# {name}\n", text, re.M).start()
    nxt = re.search(rf"^# {names[i+1]}\n", text, re.M).start() if i + 1 < len(names) else text.index("# Jac-native review")
    sec = text[start:nxt]
    d = HERE / name.lower(); d.mkdir(exist_ok=True)
    spec = re.search(r"## spec\.md \(user prompt\)\n````markdown\n(.*?)\n````", sec, re.S).group(1)
    (d / "spec.md").write_text(spec.strip() + "\n")
    seeds = re.findall(r"## Seed file `([^`]+)`.*?\n````\w*\n(.*?)\n````", sec, re.S)
    for fn, body in seeds:
        (d / fn).write_text(body + "\n")
    acc = sec[sec.index("## acceptance.md (tester only)") + len("## acceptance.md (tester only)\n"):]
    (d / "acceptance.md").write_text(acc.strip() + "\n")
    print(f"{name:14} spec={len(spec):5} seeds={[s[0] for s in seeds]}")
