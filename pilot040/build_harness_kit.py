"""Build the Jac part of the harness from one pinned jac binary.

Outputs (in --out):
  skills/                 all bundled guides exported as Agent Skills (installed for the model; kept at train time)
  reference_block.md      version info + 0.40 changes + essential guides, wrapped in markers.
                          Append to the END of the system prompt (after harness rules / tool defs).
                          Stripped at training time with strip_reference().
Usage: python build_harness_kit.py --jac /path/to/jac --out kit_dir
"""
import argparse, pathlib, re, subprocess

BEGIN, END = "<jac_reference>", "</jac_reference>"
ESSENTIAL = [
    "jac-essentials",
    "jac-core-cheatsheet", "jac-has-fields", "jac-types",
    "jac-node-edge-patterns", "jac-walker-patterns",
    "jac-codespaces", "jac-fullstack-patterns",
    "jac-sv-endpoints", "jac-sv-persistence",
    "jac-sv-auth", "jac-cl-auth",
    "jac-cl-components", "reference/agent-patterns/jac-cl-components",
    "jac-cl-routing", "jac-shadcn-components",   # 0.40 routes: pages/ exports must return JsxPage / JsxLayout
    "jac-scaffold", "jac-testing",
]

def run(jac, *args):
    return subprocess.run([jac, *args], capture_output=True, text=True, check=True).stdout

def body(jac, name):
    return re.sub(r"\A---\n.*?\n---\n", "", run(jac, "guide", name)).strip()

def version_block(jac):
    ver = run(jac, "--version").strip().splitlines()[-1]
    # Titles of breaking changes: tells a model that half-remembers older Jac what moved, cheaply.
    secs = run(jac, "guide", "community/breaking-changes", "--sections").splitlines()
    changes = [l.split("  ", 1) for l in secs if "  " in l][1:]  # [slug, title]; skip page title
    lines = [f"- {t.strip()}" for _, t in changes]
    return (f"## Toolchain\n{ver}. The installed guides match this version; older Jac you may remember can be wrong.\n"
            "Look things up with `jac guide <name>` / `--sections` / `--section <slug>` / `--search <kw>`, "
            "or load the installed jac-* skills.\n\n## Breaking changes vs older Jac (details: `jac guide community/breaking-changes --sections`, then `--section <slug>`)\n" + "\n".join(lines))

def strip_reference(system_prompt: str) -> str:
    """Training-time view: drop the preloaded reference, keep everything else byte-identical."""
    return re.sub(rf"\n*{re.escape(BEGIN)}.*?{re.escape(END)}\n*", "\n", system_prompt, flags=re.S).rstrip() + "\n"

if __name__ == "__main__":
    ap = argparse.ArgumentParser(); ap.add_argument("--jac", required=True); ap.add_argument("--out", required=True)
    a = ap.parse_args(); out = pathlib.Path(a.out); out.mkdir(parents=True, exist_ok=True)
    run(a.jac, "guide", "--export", str(out / "skills"))
    docs = "\n\n".join(f'<skill name="{n}">\n{body(a.jac, n)}\n</skill>' for n in ESSENTIAL)
    block = f"{BEGIN}\n# Jac reference (preloaded)\n\n{version_block(a.jac)}\n\n{docs}\n{END}\n"
    (out / "reference_block.md").write_text(block)
    n_sk = len(list((out / "skills").glob("*/SKILL.md")))
    print(f"skills installed: {n_sk}; reference_block.md: {len(block):,} chars")
