"""Run action steps (open, fill, click, expect) against the app in a headless browser (decisions 0004, 0006)."""
import os;
import re;
import time;
import signal;
import shutil;
import subprocess;
import hashlib;
import json;
import from urllib.request { urlopen, Request }
import from testlock { test_lock }
import from check { jac_version }
import from typing { Any }

"""Run a command in `cwd`. A `jac browse` call gets its own browser session per app copy, so runs in parallel do not share a browser."""
glob BROWSER: dict = {"who": ""};

def sh(args: list[str], cwd: str, timeout: int = 60) -> str {
    # `as NAME` steps switch to another browser (its own cookies and storage), for two users or two tabs at once.
    if args[:2] == ["jac", "browse"] { args = args[:2] + ["-s", "s" + hashlib.md5(cwd.encode()).hexdigest()[:10] + BROWSER["who"]] + args[2:]; }
    p = subprocess.run(args, cwd=cwd, capture_output=True, text=True, timeout=timeout);
    return p.stdout + p.stderr;
}

def http_status(url: str) -> int {
    try { return urlopen(url, timeout=3).status; } except Exception as e { return getattr(e, "code", 0) or 0; }
}

"""Find the @eN reference of the first element whose line contains the label."""
def find_ref(snapshot: str, label: str) -> str {
    for line in snapshot.split("\n") {
        if f'"{label}"' in line {
            m = re.search(r"@e\d+", line);
            if m and ("button" in line or "textbox" in line or "link" in line) { return m.group(0); }
        }
    }
    return "";
}

"""Wait until the snapshot satisfies `want`, up to `limit` seconds. Returns the last snapshot."""
def wait_snapshot(cwd: str, want: str, limit: float = 10.0) -> str {
    end = time.time() + limit;
    snap = "";
    while time.time() < end {
        snap = sh(["jac", "browse", "snapshot"], cwd);
        if want in snap { return snap; }
        time.sleep(0.5);
    }
    return snap;
}

"""The text a user sees on the page, with runs of whitespace joined to one space. Text in fields (inputs, textareas,
editors) counts too, so an app never needs to echo a field's text elsewhere just to pass a check. Passwords do not."""
def page_text(cwd: str) -> str {
    js = "document.body.innerText + ' ' + [...document.querySelectorAll('input:not([type=password]), textarea')].map(e => e.value).join(' ')";
    return " ".join(sh(["jac", "browse", "eval", js], cwd).split());
}

"""Wait until `want` is in the visible text, up to `limit` seconds."""
def wait_text(cwd: str, want: str, limit: float = 10.0) -> bool {
    end = time.time() + limit;
    while time.time() < end {
        if want in page_text(cwd) { return True; }
        time.sleep(0.5);
    }
    return False;
}

"""JS that finds the element a user would call `label`: aria-label, title, placeholder, data-testid, alt,
then the smallest visible element whose own text is exactly the label."""
glob FIND_JS: str = """
const vis = (e) => { const r = e.getBoundingClientRect(); return r.width > 0 && r.height > 0; };
const find = (label) => {
  if (!label) return null;
  if (label === "canvas") return [...document.querySelectorAll('canvas')].find(vis) || null;
  const lab = [...document.querySelectorAll('label')].find(l => l.innerText.trim() === label && l.control && vis(l.control));
  if (lab) return lab.control;
  const attrs = ['aria-label', 'title', 'placeholder', 'data-testid', 'alt'];
  for (const a of attrs) { const e = [...document.querySelectorAll(`[${a}]`)].find(x => x.getAttribute(a) === label && vis(x)); if (e) return e; }
  let best = null;
  for (const e of document.querySelectorAll('body *')) {
    if (!vis(e) || e.tagName === 'SCRIPT' || e.tagName === 'STYLE') continue;
    if ((e.innerText ?? e.textContent ?? '').trim() === label && (!best || best.contains(e))) best = e;
  }
  return best;
};
const center = (e) => { const r = e.getBoundingClientRect(); return [r.left + r.width / 2, r.top + r.height / 2]; };
const fire = (el, type, x, y, extra) => {
  const o = {bubbles: true, cancelable: true, composed: true, clientX: x, clientY: y, button: 0, pointerId: 1, isPrimary: true, pointerType: 'mouse', ...(extra || {})};
  el.dispatchEvent(type.startsWith('pointer') ? new PointerEvent(type, o) : new MouseEvent(type, o));
};
""";

"""Drag `src` onto `dst`, both found by label. Sends pointer and mouse moves in steps (dnd-kit, react-dnd, hand-written
handlers) and the HTML5 drag events (draggable=true lists)."""
def drag_js(src: str, dst: str) -> str {
    return "(async () => {" + FIND_JS + f"""
const spot = {json.dumps(dst)}.split(' @ ');
const s = find({json.dumps(src)}), d = find(spot[0].trim());
if (!s) return 'no source'; if (!d) return 'no target';
const [x0, y0] = center(s);
let [x1, y1] = center(d);
if (spot.length > 1) {{ const r = d.getBoundingClientRect(), f = spot[1].split(',').map(Number); x1 = r.left + f[0] * r.width; y1 = r.top + f[1] * r.height; }}
const sleep = (ms) => new Promise(r => setTimeout(r, ms));
fire(s, 'pointerdown', x0, y0, {{buttons: 1}}); fire(s, 'mousedown', x0, y0, {{buttons: 1}});
for (let i = 1; i <= 12; i++) {{
  const x = x0 + (x1 - x0) * i / 12, y = y0 + (y1 - y0) * i / 12;
  const t = document.elementFromPoint(x, y) || d;
  fire(t, 'pointermove', x, y, {{buttons: 1}}); fire(t, 'mousemove', x, y, {{buttons: 1}});
  await sleep(25);
}}
const t = document.elementFromPoint(x1, y1) || d;
fire(t, 'pointerup', x1, y1); fire(t, 'mouseup', x1, y1);
if (s.draggable || s.closest('[draggable=true]')) {{
  const src = s.closest('[draggable=true]') || s, dt = new DataTransfer();
  const dragEv = (el, type) => el.dispatchEvent(new DragEvent(type, {{bubbles: true, cancelable: true, clientX: type === 'dragstart' ? x0 : x1, clientY: type === 'dragstart' ? y0 : y1, dataTransfer: dt}}));
  dragEv(src, 'dragstart'); await sleep(20); dragEv(t, 'dragenter'); dragEv(t, 'dragover'); await sleep(20); dragEv(t, 'drop'); dragEv(src, 'dragend');
}}
return 'ok';
}})()""";
}

"""Click the element called `label` with pointer, mouse and click events, and focus it, for elements with no button role."""
def click_js(label: str) -> str {
    return "(() => {" + FIND_JS + f"""
const el = find({json.dumps(label)}); if (!el) return 'none';
el.scrollIntoView({{block: 'center', inline: 'center'}});
const [x, y] = center(el);
for (const t of ['pointerdown', 'mousedown', 'pointerup', 'mouseup', 'click']) fire(el, t, x, y, t.endsWith('down') ? {{buttons: 1}} : {{}});
if (el.focus) el.focus();
return 'ok';
}})()""";
}

"""Fill the field called `label` by script: a <select> picks the option with that text (or value); other fields get the
value through the native setter plus input and change events, so React state sees it."""
def fill_js(label: str, text: str) -> str {
    return "(() => {" + FIND_JS + f"""
const el = find({json.dumps(label)}), v = {json.dumps(text)};
if (!el) return 'none';
if (el.tagName === 'SELECT') {{
  const o = [...el.options].find(o => o.text.trim() === v || o.value === v); if (!o) return 'no option ' + v;
  const set = Object.getOwnPropertyDescriptor(HTMLSelectElement.prototype, 'value').set; set.call(el, o.value);
}} else if ('value' in el) {{
  const proto = el.tagName === 'TEXTAREA' ? HTMLTextAreaElement.prototype : HTMLInputElement.prototype;
  Object.getOwnPropertyDescriptor(proto, 'value').set.call(el, v);
}} else return 'not a field';
el.dispatchEvent(new Event('input', {{bubbles: true}})); el.dispatchEvent(new Event('change', {{bubbles: true}}));
return 'ok';
}})()""";
}

"""Draw one stroke on the element called `label` (\"canvas\" = the first visible canvas) through points given as
fractions of its box, \"x,y x,y ...\" with 0..1 values."""
def draw_js(label: str, points: str) -> str {
    return "(async () => {" + FIND_JS + f"""
const el = find({json.dumps(label)}); if (!el) return 'no element';
const r = el.getBoundingClientRect();
const pts = {json.dumps(points)}.trim().split(/\s+/).map(p => p.split(',').map(Number)).map(([fx, fy]) => [r.left + fx * r.width, r.top + fy * r.height]);
if (pts.length < 1) return 'no points';
const sleep = (ms) => new Promise(res => setTimeout(res, ms));
const at = (x, y) => document.elementFromPoint(x, y) || el;
fire(at(...pts[0]), 'pointerdown', ...pts[0], {{buttons: 1}}); fire(at(...pts[0]), 'mousedown', ...pts[0], {{buttons: 1}});
for (let k = 1; k < pts.length; k++) {{
  const [xa, ya] = pts[k - 1], [xb, yb] = pts[k];
  for (let i = 1; i <= 8; i++) {{
    const x = xa + (xb - xa) * i / 8, y = ya + (yb - ya) * i / 8;
    fire(at(x, y), 'pointermove', x, y, {{buttons: 1}}); fire(at(x, y), 'mousemove', x, y, {{buttons: 1}}); await sleep(15);
  }}
}}
const [xe, ye] = pts[pts.length - 1];
fire(at(xe, ye), 'pointerup', xe, ye); fire(at(xe, ye), 'mouseup', xe, ye); fire(at(xe, ye), 'click', xe, ye);
return 'ok';
}})()""";
}

"""Run the steps of one action against a running app."""
def run_steps(project_dir: str, base: str, steps: list[list[str]], srv: dict = {}) -> dict {
    done: list[str] = [];
    BROWSER["who"] = "";
    status = "ok";
    message = "";
    for step in steps {
        verb = step[0];
        arg = step[1] if len(step) > 1 else "";
        if verb == "open" {
            sh(["jac", "browse", "open", base + arg], project_dir);
            wait_snapshot(project_dir, "RootWebArea");
        } elif verb == "click" or verb == "fill" {
            snap = wait_snapshot(project_dir, f'"{arg}"');
            ref = find_ref(snap, arg);
            if not ref and verb == "click" {
                # Not a button, link or field (a graph node, a card, a cell): click the element a user would call that.
                out = sh(["jac", "browse", "eval", click_js(arg)], project_dir);
                if "ok" not in out { status = "failed"; message = f'click "{arg}": no such element on the page'; break; }
                time.sleep(0.3);
                done.append(" ".join(step) + " -> ok");
                continue;
            }
            if not ref and verb == "fill" {
                out = sh(["jac", "browse", "eval", fill_js(arg, step[2])], project_dir);
                if "ok" not in out { status = "failed"; message = f'fill "{arg}": ' + ("no such field on the page" if "none" in out else out.strip()[:120]); break; }
                done.append(" ".join(step) + " -> ok");
                continue;
            }
            if not ref { status = "failed"; message = f'{verb} "{arg}": no such element on the page'; break; }
            if verb == "click" { sh(["jac", "browse", "click", ref], project_dir); }
            else { sh(["jac", "browse", "fill", ref, step[2]], project_dir); }
        } elif verb == "press" {
            sh(["jac", "browse", "press", arg], project_dir);
        } elif verb == "wait" {
            time.sleep(float(arg));
        } elif verb == "expect_not" {
            time.sleep(1.0);
            if arg in page_text(project_dir) { status = "failed"; message = f'expect_not "{arg}": text is on the page'; break; }
        } elif verb == "as" {
            # Switch browsers: `as B` opens or returns to a second user's browser, `as A` (or `as`) back to the first.
            BROWSER["who"] = "" if arg in ("", "A") else "-" + re.sub(r"[^A-Za-z0-9]", "", arg);
        } elif verb == "restart" {
            # Stop the server, wait, start it again with the data kept; the browsers stay open, as a user's tab would.
            if not srv { status = "failed"; message = "restart: no server to restart here"; break; }
            os.killpg(srv["server"].pid, signal.SIGTERM);
            time.sleep(float(arg or "2"));
            srv["server"] = start_server(srv["cmd"], project_dir, srv["port"], srv["logf"]);
            if not wait_ready(base + srv["ready"]) { status = "failed"; message = "restart: the app did not start again"; break; }
        } elif verb == "open_from" {
            # Open, in this browser, the page another browser is on now (a room link, a share link).
            mine = BROWSER["who"];
            BROWSER["who"] = "" if arg in ("", "A") else "-" + re.sub(r"[^A-Za-z0-9]", "", arg);
            there = sh(["jac", "browse", "eval", "location.href"], project_dir).strip().strip('"');
            BROWSER["who"] = mine;
            if not there.startswith("http") { status = "failed"; message = f'open_from "{arg}": that browser has no page open'; break; }
            sh(["jac", "browse", "open", there], project_dir);
            wait_snapshot(project_dir, "RootWebArea");
        } elif verb == "type" {
            # Type into whatever has focus (a cell editor opened by a key, a contenteditable), as real key presses.
            tag = sh(["jac", "browse", "eval", "(() => { document.querySelectorAll('[data-jach-focus]').forEach(e => e.removeAttribute('data-jach-focus')); const a = document.activeElement; if (!a || a === document.body) return 'none'; a.setAttribute('data-jach-focus', '1'); return 'ok'; })()"], project_dir);
            if "ok" not in tag { status = "failed"; message = f'type "{arg}": nothing on the page has focus; click or press a key that starts editing first'; break; }
            sh(["jac", "browse", "type", "[data-jach-focus]", arg], project_dir);
        } elif verb == "drag" {
            out = sh(["jac", "browse", "eval", drag_js(arg, step[2])], project_dir);
            if "ok" not in out { status = "failed"; message = f'drag "{arg}" to "{step[2]}": {out.strip()[:120]}'; break; }
            time.sleep(0.8);
        } elif verb == "draw" {
            out = sh(["jac", "browse", "eval", draw_js(arg, step[2])], project_dir);
            if "ok" not in out { status = "failed"; message = f'draw on "{arg}": {out.strip()[:120]}'; break; }
            time.sleep(0.5);
        } elif verb == "expect_url" {
            # The page's path starts with `arg`: the app moved to another page, not only redrew this one.
            end = time.time() + 10.0;
            path = "";
            while time.time() < end {
                path = sh(["jac", "browse", "eval", "location.pathname"], project_dir).strip().strip('"');
                if path.startswith(arg) { break; }
                time.sleep(0.5);
            }
            if not path.startswith(arg) { status = "failed"; message = f'expect_url "{arg}": the page is at {path}'; break; }
        } elif verb == "reload" {
            # Load the current address again, as a user pressing reload or opening a shared link would.
            sh(["jac", "browse", "eval", "location.reload()"], project_dir);
            time.sleep(1.0);
            wait_snapshot(project_dir, "RootWebArea");
        } elif verb == "expect" {
            if not wait_text(project_dir, arg) { status = "failed"; message = f'expect "{arg}": text not on the page'; break; }
        }
        done.append(" ".join(step) + " -> ok");
    }
    console = sh(["jac", "browse", "console"], project_dir);
    BROWSER["who"] = "";
    errs = [ln for ln in console.split("\n") if "[error]" in ln and "favicon.ico" not in ln];
    if status == "failed" and errs { message += "; " + errs[0][:200]; }
    if status == "failed" {
        snap = sh(["jac", "browse", "snapshot"], project_dir);
        done.append("page at failure:\n" + snap[:1500]);
    }
    return {"status": status, "message": message, "text": "\n".join(done)};
}

"""Error lines from the app's server log, for a failed action."""
def server_errors(project_dir: str) -> str {
    path = os.path.join(project_dir, ".jach-server.log");
    if not os.path.isfile(path) { return ""; }
    lines = open(path).read().split("\n");
    rows = [ln.strip() for ln in lines if re.search(r"Error|error\[|Traceback|Exception", ln)];
    # A client build failure names the compiled file, line and the code around it on the lines after "error during build:";
    # without them the model only sees "Vite build failed".
    build: list[str] = [];
    for (i, ln) in enumerate(lines) {
        if "error during build" in ln { build = [x.rstrip() for x in lines[i + 1:i + 10] if x.strip()]; break; }
    }
    text = ("\nserver log:\n" + "\n".join(rows[-5:])) if rows else "";
    return text + ("\nclient build error (compiled JavaScript, from the .jac file of the same name):\n" + "\n".join(build) if build else "");
}

"""Accounts the requirement says already exist: [{"username" and/or "email", "password"}]. Jac 0.40 documents no way for app
code to create accounts, so the harness signs them up through the app's own `/user/register` after every server start on
fresh data, as a test fixture would (decided 2026-12-07). Filled once from the spec's `accounts` by cli.jac."""
glob ACCOUNTS: list[dict] = [];

"""Sign up every account in ACCOUNTS on the app at `base`; the ones that failed, with the reason."""
def register_accounts(base: str) -> list[str] {
    probs: list[str] = [];
    for acc in ACCOUNTS {
        ids = [{"type": k, "value": acc[k]} for k in ("username", "email") if acc.get(k)];
        body = json.dumps({"identities": ids, "credential": {"type": "password", "password": acc["password"]}}).encode();
        req = Request(base + "/user/register", data=body, headers={"Content-Type": "application/json"}, method="POST");
        try {
            urlopen(req, timeout=30).read();
        } except Exception as e {
            detail = "";
            try { detail = e.read().decode()[:300]; } except Exception { detail = ""; }
            probs.append(f"{ids[0]['value'] if ids else '?'}: {e} {detail}".strip());
        }
    }
    return probs;
}

"""Start the app's server in its own process group, logging to `logf`."""
def start_server(cmd: list[str], project_dir: str, port: int, logf: any) -> any {
    return subprocess.Popen(cmd, cwd=project_dir, env={**os.environ, "PORT": str(port)}, stdin=subprocess.DEVNULL, stdout=logf, stderr=subprocess.STDOUT, start_new_session=True);
}

glob JAC_SERVE: list[str] = [];

"""The command that serves a Jac app on a port: `jac run --no-dev -p` from Jac 0.40 on, `jac start main.jac --port` before
(0.36 has no `--no-dev`, and its `jac run` does not serve). Read once from the installed version."""
def serve_cmd(port: int) -> list[str] {
    if not JAC_SERVE {
        parts = [int(x) for x in re.findall(r"\d+", jac_version())[:2]] + [0, 0];
        JAC_SERVE.append("run" if (parts[0], parts[1]) >= (0, 40) else "start");
    }
    return ["jac", "run", "--no-dev", "-p", str(port)] if JAC_SERVE[0] == "run" else ["jac", "start", "main.jac", "--port", str(port)];
}

"""Wait until `url` returns 200, up to 3 minutes."""
def wait_ready(url: str, proc: Any = None) -> bool {
    for i in range(90) {
        if http_status(url) == 200 { return True; }
        # A server that has exited will not become ready: report now, not after 180 s (g2048 run, 2026-11-19).
        if proc is not None and proc.poll() is not None { return False; }
        time.sleep(2);
    }
    return False;
}

"""Close the first browser and every other browser the actions switched to with `as`."""
def close_browsers(project_dir: str, actions: list[dict]) -> None {
    others: list[str] = [""];
    for a in actions {
        for st in a["steps"] {
            if str(st[0]) == "as" and len(list(st)) > 1 and str(st[1]) not in ("", "A") { others.append("-" + re.sub(r"[^A-Za-z0-9]", "", str(st[1]))); }
        }
    }
    for who in set(others) { BROWSER["who"] = who; sh(["jac", "browse", "close"], project_dir); }
    BROWSER["who"] = "";
}

"""Start the app once, run every action, stop the app."""
def run_actions(project_dir: str, port: int, actions: list[dict], start: list[str] = []) -> list[dict] {
    with test_lock() { return run_actions_unlocked(project_dir, port, actions, start); }
}

def run_actions_unlocked(project_dir: str, port: int, actions: list[dict], start: list[str] = []) -> list[dict] {
    # A non-Jac app names its own start command; it serves on $PORT and is ready when / returns 200.
    cmd = start if start else serve_cmd(port);
    ready_path = "/" if start else "/static/client.js";
    base = f"http://127.0.0.1:{port}";
    # Jac keys an app's stored data by its directory, in a machine-wide store. A fresh copy means empty data.
    src_dir = project_dir;
    project_dir = f"{src_dir}-gate-{time.time_ns()}";
    shutil.copytree(src_dir, project_dir, symlinks=True);
    results: list[dict] = [];
    # The server is restarted before the last action, data kept: state held only in memory does not pass.
    groups = [actions[:-1], actions[-1:]] if len(actions) > 1 else [actions];
    for (gi, group) in enumerate(groups) {
        logf = open(os.path.join(project_dir, ".jach-server.log"), "a");
        srv: dict = {"server": start_server(cmd, project_dir, port, logf), "cmd": cmd, "port": port, "logf": logf, "ready": ready_path};
        try {
            if not wait_ready(base + ready_path, srv["server"]) {
                errs = server_errors(project_dir);
                shutil.rmtree(project_dir, ignore_errors=True);
                return results + [{"name": a["name"], "status": "failed", "message": f"the app did not start: {ready_path} never returned 200", "text": errs.strip()} for a in group];
            }
            # The seed accounts exist before the first action (the data is fresh here, kept across the restart before the last).
            setup = register_accounts(base) if gi == 0 and ACCOUNTS else [];
            # JACH_SHOTS=<dir>: screenshot the page as it loads, and the page as each action ends (where it failed, if it did).
            shots = os.environ.get("JACH_SHOTS", "");
            if shots and gi == 0 {
                os.makedirs(shots, exist_ok=True);
                sh(["jac", "browse", "open", base + "/"], project_dir);
                wait_snapshot(project_dir, "RootWebArea");
                time.sleep(2.0);
                sh(["jac", "browse", "screenshot", os.path.join(shots, "00-load.png")], project_dir);
            }
            for a in group {
                r = run_steps(project_dir, base, a["steps"], srv);
                r["name"] = a["name"];
                if shots {
                    slug = re.sub(r"[^a-z0-9]+", "-", str(a["name"]).lower()).strip("-");
                    sh(["jac", "browse", "screenshot", os.path.join(shots, f"{len(results) + 1:02d}-{slug}.png")], project_dir);
                }
                if gi == 1 and r["status"] != "ok" { r["message"] = "after a server restart: " + r["message"]; }
                if r["status"] != "ok" { r["text"] += server_errors(project_dir); }
                if r["status"] != "ok" and setup { r["text"] += "\ntest setup: these seed accounts could not be signed up through /user/register: " + "; ".join(setup); }
                results.append(r);
                # Every action starts with fresh browsers: no login, cookie or storage left over from the one before.
                close_browsers(project_dir, [a]);
            }
            close_browsers(project_dir, group);
        } finally {
            # The server may have exited already (a broken app); then there is nothing to stop.
            try { os.killpg(srv["server"].pid, signal.SIGTERM); } except ProcessLookupError { }
            logf.close();
            time.sleep(2);
        }
    }
    shutil.rmtree(project_dir, ignore_errors=True);
    return results;
}
