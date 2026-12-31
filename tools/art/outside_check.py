"""THE VIEWS OUT OF THE BUILDING, CHECKED (round 59): every window, stairwell, balcony and the lobby's way out shows the opening's own city.

    python3 tools/art/outside_check.py             # the gate: run the three generators without letting them write, compare with the files on disk
    python3 tools/art/outside_check.py --selftest  # prove that the comparison can fail

They are painted from the opening's sky and buildings (tools/art/opening_sky.py, opening_city.py, opening_garden.py), so a change THERE makes these out of date.
Regenerate: python3 tools/art/cityscape.py && python3 tools/art/balcony.py && python3 tools/art/lobby_exit.py
"""
import builtins
import contextlib
import io
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from PIL import Image  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))
ASSETS = os.path.join(ROOT, 'assets') + os.sep


@contextlib.contextmanager
def dry_run(bad, seen):
    """While this is open nothing is written: a picture or a text file that would be saved under assets/ is compared with what is there (`bad` collects the
    differences, `seen` everything compared); one that would be saved anywhere else (the contact sheets) is dropped."""
    real_save, real_open = Image.Image.save, builtins.open

    def judge(path, same):
        path = os.path.abspath(os.fspath(path))
        if not path.startswith(ASSETS):
            return
        rel = os.path.relpath(path, ROOT)
        seen.append(rel)
        if not os.path.exists(path):
            bad.append('missing ' + rel)
        elif not same(path):
            bad.append('stale ' + rel)

    def save(self, fp, *_a, **_k):
        def same(path):
            with Image.open(path) as was:
                return was.size == self.size and was.convert('RGBA').tobytes() == self.convert('RGBA').tobytes()
        judge(fp, same)

    class Text(io.StringIO):
        def __init__(self, path):
            super().__init__()
            self.path = path

        def close(self):
            if not self.closed:
                text = self.getvalue()

                def same(path):
                    with real_open(path) as fh:
                        return fh.read() == text
                judge(self.path, same)
            super().close()

    def open_(file, mode='r', *a, **k):
        return Text(file) if 'w' in mode and 'b' not in mode else real_open(file, mode, *a, **k)

    Image.Image.save, builtins.open = save, open_
    try:
        yield
    finally:
        Image.Image.save, builtins.open = real_save, real_open


def check():
    import balcony
    import cityscape
    import lobby_exit
    bad, seen = cityscape.self_check(), []
    with contextlib.redirect_stdout(io.StringIO()):
        for tool in (cityscape, balcony, lobby_exit):
            with dry_run(bad, seen):
                tool.main()
    return bad, seen


def selftest():
    """A picture one pixel different, one of another size, a missing one and a changed text must each be caught, an untouched one must not, and nothing be written."""
    path = os.path.join(ASSETS, 'city', 'view_1_0.png')
    with Image.open(path) as im:
        was = im.convert('RGBA')
    before = open(path, 'rb').read()
    off = was.copy()
    off.putpixel((3, 3), (255, 0, 255, 255))
    bad, seen = [], []
    with dry_run(bad, seen):
        was.save(path)
        off.save(path)
        was.crop((0, 0, 10, 10)).save(path)
        was.save(os.path.join(ASSETS, 'city', 'no_such_view.png'))
        with open(os.path.join(ASSETS, 'city', 'city_meta.json'), 'w') as fh:
            fh.write('{}')
    ok = len(bad) == 4 and len(seen) == 5 and open(path, 'rb').read() == before and not os.path.exists(os.path.join(ASSETS, 'city', 'no_such_view.png'))
    print('outside_check selftest:', 'ok' if ok else 'BROKEN %s %s' % (bad, seen))
    return ok


if __name__ == '__main__':
    if not selftest():
        sys.exit(1)
    if '--selftest' in sys.argv:
        sys.exit(0)
    wrong, compared = check()
    if wrong or len(compared) < 40:
        print('OUTSIDE: the views out of the building are out of date or wrong (%d files compared):' % len(compared))
        for w in wrong[:12]:
            print('  ', w)
        sys.exit(1)
    print('views out of the building current (%d files)' % len(compared))
