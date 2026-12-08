"""Which Jac builds the apps. The harness runs on its own Jac; every `jac` it starts for an app (create, check, test, serve)
is the app Jac, put first on PATH through a small wrapper. The default is Jac 0.40: 0.36 has full-stack bugs that break
the apps it builds.

  JACH_JAC=<path to a jac>   use that one
  JACH_JAC=path              use whatever `jac` is on PATH (no wrapper)"""
import os;
import pwd;
import shutil;
import subprocess;

"""Where a Jac 0.40 is looked for when JACH_JAC is not set (the real home, also when HOME points elsewhere)."""
def default_candidates -> list[str] {
    home = pwd.getpwuid(os.getuid()).pw_dir;
    return [os.path.join(home, "miniforge3", "envs", "jac040", "bin", "jac"), os.path.join(home, ".local", "bin", "jac-0.40")];
}

"""The version a jac binary prints, such as 0.40.2; empty when it does not run."""
def version_of(path: str) -> str {
    try {
        words = subprocess.run([path, "--version"], capture_output=True, text=True, timeout=60).stdout.split();
        return words[1] if len(words) > 1 else "";
    } except Exception { return ""; }
}

"""Put the app Jac first on PATH for this process and everything it starts. Returns a line saying which Jac it is."""
def use_app_jac -> str {
    want = os.environ.get("JACH_JAC", "");
    if want == "path" { return "app jac: the one on PATH, " + version_of("jac"); }
    found = want if want else "";
    if not found {
        for c in default_candidates() { if os.path.isfile(c) and version_of(c).startswith("0.40") { found = c; break; } }
    }
    if not found {
        return "app jac: no Jac 0.40 found (set JACH_JAC to one); using the one on PATH, " + version_of("jac");
    }
    ver = version_of(found);
    if not ver { return f"app jac: {found} does not run; using the one on PATH, " + version_of("jac"); }
    # Each Jac version keeps its own cache (its Postgres cluster and runtime), as versions do not share one.
    home = os.environ.get("HOME", "") or pwd.getpwuid(os.getuid()).pw_dir;
    cache = os.path.join(home, ".cache", "jach", "jac-" + ver);
    os.makedirs(os.path.join(cache, "pg"), exist_ok=True);
    shared_pg = os.path.join(home, ".cache", "jac", "pg", "dist");
    if os.path.isdir(shared_pg) and not os.path.isdir(os.path.join(cache, "pg", "dist")) {
        shutil.copytree(shared_pg, os.path.join(cache, "pg", "dist"), symlinks=True);
    }
    bin_dir = os.path.join(cache, "bin");
    os.makedirs(bin_dir, exist_ok=True);
    with open(os.path.join(bin_dir, "jac"), "w") as f {
        f.write(f'#!/bin/sh\nexport JAC_CACHE_HOME="{cache}" JAC_SERVE_WORKERS=1\nexec "{found}" "$@"\n');
    }
    os.chmod(os.path.join(bin_dir, "jac"), 0o755);
    os.environ["PATH"] = bin_dir + os.pathsep + os.environ.get("PATH", "");
    return f"app jac: {ver} ({found})";
}
