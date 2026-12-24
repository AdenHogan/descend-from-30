"""One record that many generators add to (assets/rooms/nest_meta.json: every painted room writes its own lines into it).

build_all.py runs the room scripts side by side, and "read it, add mine, write it back" loses whatever another script wrote in between (round 59: a room's lying thing vanished from its
record that way, and only a game suite noticed). So: one at a time, and the file is swapped in whole.
"""
import hashlib
import json
import os
import tempfile
import time

STALE = 60.0        # a lock older than this was left by a script that died


def update(path, change, text):
    """Read `path` (a dict; {} if there is none), let change(data) alter it, write text(data). A file that will not read stops the build - taken for empty, it would lose every other room's lines."""
    lock = os.path.join(tempfile.gettempdir(), 'shared_json_%s.lock' % hashlib.sha1(os.path.abspath(path).encode()).hexdigest()[:16])
    while True:
        try:
            os.close(os.open(lock, os.O_CREAT | os.O_EXCL))
            break
        except FileExistsError:
            try:
                if time.time() - os.path.getmtime(lock) > STALE:
                    os.remove(lock)
            except OSError:
                pass                                       # (it has just been let go)
            time.sleep(0.01)
    try:
        data = {}
        if os.path.exists(path):
            with open(path) as f:
                data = json.load(f)
        change(data)
        tmp = '%s.%d.tmp' % (path, os.getpid())
        with open(tmp, 'w') as f:
            f.write(text(data))
        os.replace(tmp, path)
    finally:
        os.remove(lock)


def lines(data, **how):
    """A dict written one entry a line, sorted, so a regenerated room changes its own lines and no others."""
    return '{\n' + ',\n'.join(' %s: %s' % (json.dumps(k), json.dumps(data[k], **how)) for k in sorted(data)) + '\n}\n'
