#!/usr/bin/env python3
"""A small Pixel Lab REST client for the art tools (NOT part of the game; nothing in the game or the gate imports it).

THE TOKEN IS NEVER IN THIS REPO. In a Claude cloud session the session's network proxy adds the token to every request for api.pixellab.ai (the owner
saved it on the secure `request_credential` card), so this client sends NO Authorization header at all. On a machine of your own, put the token in the
environment and the client sends it:

    export PIXELLAB_TOKEN=...            # from https://www.pixellab.ai/account; never paste it into a file, a commit or the chat

    python3 tools/pixellab/pixellab_client.py balance          # free: credits and the trial / subscription generations left
    python3 tools/pixellab/pixellab_client.py job <job_id>     # a background job's status (frames are in `last_response`)

The API (docs/PIXELLAB.md): base `https://api.pixellab.ai/v2`; most generation calls are ASYNC (they answer with a `background_job_id`; `wait` polls
`GET /background-jobs/{id}` until `completed`). Images travel as `{"type": "base64", "base64": "<raw base64 PNG>", "format": "png"}`. Only the standard
library is needed, except the two image helpers (`to_b64` / `from_b64`), which need Pillow."""
import base64
import io
import json
import os
import sys
import time
import urllib.error
import urllib.request

BASE = "https://api.pixellab.ai/v2"
USER_AGENT = "art-tools/1.0"


class PixelLabError(RuntimeError):
    """Any refusal or failure: the message carries the HTTP code and the service's own words."""


def request(method, path, body=None, timeout=120):
    """One call. Returns the decoded JSON (None for an empty body). The token comes from PIXELLAB_TOKEN when set, else the proxy supplies it."""
    headers = {"Accept": "application/json", "User-Agent": USER_AGENT}
    token = os.environ.get("PIXELLAB_TOKEN", "").strip()
    if token:
        headers["Authorization"] = "Bearer " + token
    data = None
    if body is not None:
        data = json.dumps(body).encode("utf-8")
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(BASE + path, data=data, method=method, headers=headers)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            raw = resp.read().decode("utf-8")
    except urllib.error.HTTPError as err:
        detail = err.read().decode("utf-8", "replace")[:800]
        raise PixelLabError("%s %s -> HTTP %d %s" % (method, path, err.code, detail)) from None
    except urllib.error.URLError as err:
        raise PixelLabError("%s %s -> %s" % (method, path, err.reason)) from None
    return json.loads(raw) if raw else None


def balance():
    """GET /balance (free): {'credits': {'type': 'usd', 'usd': 0.0}, 'subscription': {'status': 'trial', 'generations': 40.0, 'total': 40.0, ...}}."""
    return request("GET", "/balance")


def describe_balance(b):
    sub = (b or {}).get("subscription") or {}
    cred = (b or {}).get("credits") or {}
    return "credits $%.4f; %s %s: %s of %s generations left" % (
        float(cred.get("usd") or 0.0), sub.get("status"), sub.get("plan") or "(no plan)", sub.get("generations"), sub.get("total"))


def generations_left(b):
    return float(((b or {}).get("subscription") or {}).get("generations") or 0.0)


def to_b64(img):
    """A Pillow image -> the API's image object (raw base64 PNG, no data-URL prefix)."""
    buf = io.BytesIO()
    img.convert("RGBA").save(buf, format="PNG")
    return {"type": "base64", "base64": base64.b64encode(buf.getvalue()).decode("ascii"), "format": "png"}


def from_b64(obj):
    """The API's image object (or a bare / data-URL base64 string) -> a Pillow RGBA image."""
    from PIL import Image
    raw = obj.get("base64") if isinstance(obj, dict) else obj
    if not isinstance(raw, str) or not raw:
        raise PixelLabError("not an image object: %r" % (str(obj)[:120],))
    if raw.startswith("data:") and "," in raw:
        raw = raw.split(",", 1)[1]
    return Image.open(io.BytesIO(base64.b64decode(raw))).convert("RGBA")


def submit(path, body):
    """POST an async generation. Returns (background_job_id, the `usage` the service reports at submission, or None)."""
    resp = request("POST", path, body) or {}
    job = resp.get("background_job_id")
    if not job:
        raise PixelLabError("POST %s answered without a background_job_id: %s" % (path, json.dumps(resp)[:400]))
    return job, resp.get("usage")


def wait(job_id, every=4.0, timeout=900.0, log=None):
    """Poll a background job until it completes. Returns the whole job response ({'status', 'usage', 'last_response', ...}); raises on failure or timeout."""
    t0 = time.time()
    while True:
        resp = request("GET", "/background-jobs/" + job_id) or {}
        status = resp.get("status")
        if status == "completed":
            return resp
        if status == "failed":
            raise PixelLabError("job %s failed: %s" % (job_id, json.dumps(resp.get("last_response"))[:600]))
        if time.time() - t0 > timeout:
            raise PixelLabError("job %s was still %r after %d s" % (job_id, status, int(timeout)))
        if log:
            log("  ... %s (%d s)" % (status, int(time.time() - t0)))
        time.sleep(every)


def _main(argv):
    if len(argv) >= 2 and argv[1] == "balance":
        print(describe_balance(balance()))
        return 0
    if len(argv) >= 3 and argv[1] == "job":
        print(json.dumps(request("GET", "/background-jobs/" + argv[2]))[:2000])
        return 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    try:
        sys.exit(_main(sys.argv))
    except PixelLabError as err:
        print("ERROR:", err)
        sys.exit(1)
