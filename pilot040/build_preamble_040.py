"""Build the Jac 0.40 harness preamble straight from the toolchain's bundled guides.
Usage: python build_preamble_040.py <jac-binary> <out.md>
Source of truth = `jac guide` of that binary, so the docs always match the compiler version."""
import re, subprocess, sys
JAC, OUT = sys.argv[1], sys.argv[2]
DOCS = [  # (guide name, why)
    "jac-essentials",                              # syntax entry point + verify loop
    "jac-core-cheatsheet", "jac-has-fields", "jac-types",       # basic syntax
    "jac-node-edge-patterns", "jac-walker-patterns",            # node / walker
    "jac-codespaces", "jac-fullstack-patterns",                 # client/server placement + wiring
    "jac-sv-endpoints", "jac-sv-persistence",                   # server
    "jac-sv-auth", "jac-cl-auth",                               # login
    "jac-cl-components", "reference/agent-patterns/jac-cl-components",  # client (0.40 split the full patterns out)
    "jac-scaffold", "jac-testing",                              # scaffolding + test step of the workflow
]
def guide(name):
    r = subprocess.run([JAC, "guide", name], capture_output=True, text=True, check=True)
    return re.sub(r"\A---\n.*?\n---\n", "", r.stdout).strip()
ver = subprocess.run([JAC, "--version"], capture_output=True, text=True).stdout.strip().splitlines()[-1]
parts = [f'<skill name="{n}">\n{guide(n)}\n</skill>' for n in DOCS]
out = (f"# Jac reference (preloaded, {ver})\nThe following Jac guides are already loaded. "
       "Only run `jac guide <name>` for something not covered here.\n\n" + "\n\n".join(parts) + "\n")
open(OUT, "w").write(out)
print(f"{OUT}: {ver}, {len(DOCS)} docs, {len(out):,} chars (~{len(out)//4:,}-{len(out)//3:,} tokens)")
