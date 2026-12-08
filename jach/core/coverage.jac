"""The final review of a whole app (decided 2026-12-07, after reviewing finished rebuilds): every task can pass while
parts of the requirement were never built, and endpoints can be written that no page ever calls. After the last task the
model goes through the requirement item by item and says where each one is built, or builds it; submit checks the answer
and that every endpoint is used by a page."""
import os;
import re;
import from check { own_files }

"""The requirement as numbered items: each bullet, numbered entry or bold-headed paragraph of the spec, with its
continuation lines joined. Only the spec part counts, not the UI-label appendix or the closing paragraphs after it."""
def requirement_items(goal: str) -> list[str] {
    spec = goal.split("\n\n**UI labels.**")[0];
    items: list[str] = [];
    for line in spec.split("\n") {
        s = line.strip();
        if not s { continue; }
        starts = re.match(r"^(?:[-*]\s+|\d+\.\s+|\*\*[^*]+\*\*)", s) is not None;
        indented = line.startswith("  ") and not starts;
        if starts or not items {
            items.append(s);
        } elif indented or not line.startswith(("-", "*")) {
            items[-1] = items[-1] + " " + s;
        }
    }
    clean = [re.sub(r"\s+", " ", re.sub(r"\*\*", "", it)).strip() for it in items];
    # A bare heading ("Pages.", "Live rules.") is not an item of its own: the entries under it are.
    return [it for it in clean if not re.match(r"^[\w /-]{1,30}[.:]$", it)];
}

"""The card text listing the items, numbered from 1."""
def items_text(items: list[str]) -> str {
    return "\n".join([f"  {i + 1}. {it[:400]}" for (i, it) in enumerate(items)]);
}

"""What is wrong with the model's coverage answer: one line per item, `N. done <file>:<line> ...` or `N. missing`."""
def coverage_problems(project_dir: str, count: int, text: str) -> list[str] {
    probs: list[str] = [];
    seen: dict = {};
    for m in re.finditer(r"^\s*(\d+)\.\s*(done|missing)\b(.*)$", text, re.M | re.I) {
        seen[int(m.group(1))] = (m.group(2).lower(), m.group(3));
    }
    for k in range(1, count + 1) {
        if k not in seen { probs.append(f"item {k} has no line in coverage"); continue; }
        state = seen[k][0];
        rest = seen[k][1];
        if state == "missing" { probs.append(f"item {k} is marked missing: build it, then submit again"); continue; }
        refs = re.findall(r"([\w./\[\]()-]+\.jac):(\d+)", rest);
        if not refs { probs.append(f"item {k}: name the file and line that build it, as `{k}. done pages/index.jac:42`"); continue; }
        for (path, ln) in refs {
            full = os.path.join(project_dir, path);
            if not os.path.isfile(full) { probs.append(f"item {k}: {path} is not a file in the project"); break; }
            if int(ln) < 1 or int(ln) > len(open(full).read().split("\n")) { probs.append(f"item {k}: {path} has no line {ln}"); break; }
        }
    }
    return probs;
}

"""Whether a file is client code: a page, a component, or a file that returns JSX."""
def is_client(rel: str, src: str) -> bool {
    return rel.startswith("pages/") or rel.startswith("components/") or "JsxElement" in src or "JsxPage" in src or "JsxLayout" in src;
}

"""Endpoints (def:pub, def:protect, walker:pub, walker:protect) that no client file names, so no page can call them."""
def unused_endpoints(project_dir: str, entry_file: str = "main.jac") -> list[str] {
    client = "";
    server: list[tuple] = [];
    for rel in own_files(project_dir) {
        if not rel.endswith(".jac") or rel.endswith(".test.jac") or rel.startswith("components/ui/") or rel == entry_file { continue; }
        src = open(os.path.join(project_dir, rel)).read();
        # An import names an endpoint without calling it, so imports do not count as a use.
        if is_client(rel, src) { client += "\n" + re.sub(r"^\s*import\s+from\s+[^{\n]*\{[^}]*\}", "", src, flags=re.M); continue; }
        for m in re.finditer(r"^\s*(?:async\s+)?(?:def|walker):(?:pub|protect)\s+(\w+)[^{;]*", src, re.M) {
            if "Jsx" not in m.group(0) { server.append((m.group(1), rel)); }
        }
    }
    return [f"{name} ({rel})" for (name, rel) in server if not re.search(r"\b" + re.escape(name) + r"\b", client)];
}
