"""JACH_TEST_LOCK=<file>: one lock shared by every lane on the machine. Lanes write code at the same time, but only one at a
time runs tests or the browser gate (both build and serve the app, and a slow start reads as a failed action)."""
import os;
import fcntl;
import contextlib;
import time;

@contextlib.contextmanager
def test_lock -> any {
    path = os.environ.get("JACH_TEST_LOCK", "");
    if not path { yield None; return; }
    f = open(path, "a");
    t0 = time.time();
    fcntl.flock(f, fcntl.LOCK_EX);
    waited = time.time() - t0;
    if waited > 1 { print(f"    test lock: waited {int(waited)} s"); }
    try { yield None; } finally { fcntl.flock(f, fcntl.LOCK_UN); f.close(); }
}
