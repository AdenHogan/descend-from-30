# Pixel Lab (AI pixel-art service) — how to connect, and what it can do for Joe

**RESEARCH, 2026-12-07 — nothing has been called yet (no token).** The owner asked how to connect Pixel Lab because Joe's walk
"has been a problem" (`docs/HANDOFF.md` item 1, option (c)). Everything marked SPEC was read straight from Pixel Lab's own
public files on 2026-12-07 (`https://api.pixellab.ai/v2/openapi.json`, 149 paths, version "dev"; `https://api.pixellab.ai/v2/llms.txt`);
everything marked WEB came from their web pages through a fetch agent and was not re-checked. Plan names and prices are NOT known
(their pricing page returned 404). Re-read the spec before relying on a number: it is generated from the live API.

## Connecting

One API token (created at `https://www.pixellab.ai/account`) works for both routes (SPEC, `llms.txt`):

1. **REST** — `https://api.pixellab.ai/v2`, header `Authorization: Bearer <token>`. Most generation calls are ASYNC: they answer
   `202` with a `background_job_id`; poll `GET /v2/background-jobs/{id}` every 5-10 s until `status == completed` (frames in
   `last_response`). `GET /v2/balance` answers at once. Images travel as base64. Errors: `401` bad token, `402` no credit, `422`
   bad request, `429` too many concurrent jobs. Official clients: `pip install pixellab` (Python), a JS/TS one.
2. **Hosted MCP** (tools made for agents) — `claude mcp add pixellab https://api.pixellab.ai/mcp -t http -H "Authorization: Bearer <token>"`
   (WEB: "over 120 tools"; setup page `https://www.pixellab.ai/mcp`, tool guide `https://api.pixellab.ai/mcp/docs`, unread). **A
   `claude mcp add` run on the owner's own computer does not reach a cloud session.**

**In a cloud session use REST with the token kept as a NETWORK SECRET**: the owner types it into the secure card the
`request_credential` tool raises (host `api.pixellab.ai`, bearer) — it is never pasted into chat and never in the repo; the
session's proxy adds it to requests for that host, so our client sends a dummy `Bearer x`. The secret lives on the cloud
ENVIRONMENT (today the personal "Default", shared by all the owner's sessions; a repository-only environment is the tidier home —
their call). No restart or MCP is needed. Never commit a token, never put one in a script or an env file.

## What each endpoint can do for Joe (SPEC)

| Endpoint | What it does | Limits / cost |
| --- | --- | --- |
| `POST /interpolation-v2` | **The in-betweens of two keyframes** ("walking forward" is one of its own examples) — the passing pose between two accepted frames. The two keyframes are not returned | frames 16-128 px; **14 in-betweens when the longer side is <= 64 px** (2 above); pad the frames yourself, nothing is padded for the motion; a smaller keyframe is centred; **10 generations (about $0.08) up to 128 px; a failed job costs nothing** |
| `POST /animate-with-skeleton-v3` (beta) | A whole clip from ONE first frame plus a skeleton per frame (18 humanoid joints, x / y as 0-1 fractions) — we can SPECIFY the pose; `POST /estimate-skeleton` derives joints from an image | first frame up to 256 x 256; 3-15 frames; 3 frames = 2 generations, 8 = 3, 15 = 4; 2-3 min |
| `POST /animate-with-text-v3` | A clip from a first frame and a sentence | 4-16 frames; width x height x frames <= 524,288; the guide says 8 frames for a walk |
| `POST /animate-pixminimax` | Text animation, 4-40 frames | 64 x 64 at 8 frames = 1 generation |
| `POST /reduce-colors` | Snaps SEVERAL frames onto ONE shared palette (`palette_image` = the game's own colours) so frames stop drifting apart | total <= 512 x 512 px of frames |
| `/resize`, `/correct-pixelart`, `/unzoom`, `/remove-background` | Clean-up | resize 16-200 px, 1 generation (about $0.01) |
| `/create-character-*`, `/animate-character`, `/rotate`, `/generate-8-rotations-v3` | Their character pipeline: 4 / 8 directions, template animations | not a fit for a hand-drawn 18 x 46 sprite without a re-draw |

## What to expect (honest)

- Joe is **18 x 46 px** a frame; the models want 16-128 px canvases and work best near 64. Joe goes on ONE shared canvas (e.g. 48 x 64,
  feet on the same row in every keyframe) at native scale, and what comes back is cropped to 18 x 46, snapped to Joe's real palette
  (`reduce-colors` with the accepted frames as `palette_image`, or our own snap) and feet-aligned to the one feet baseline by our own script.
- **Style drift and hand clean-up are expected** — the output is a candidate to judge NEXT TO the accepted frames and the template
  (the owner's rule: never judge against the previous go), not a finished frame. Joe's agreed design (belt, seat, crotch, jacket) must not drift.
- **Steam's AI-content disclosure** applies to anything generated and kept — the owner decides before it ships.
- WEB, ToS "Last Updated 2026-10-30": the user owns the outputs and may use them commercially; no training other models on them;
  programmatic use only through the official API. The ToS also points at an Open RAIL-M licence (text unread).
- The owner's context rules hold for anything it draws (`CLAUDE.md` "Context"): no flat drawings, British English, no authority / cause.

## First experiment (when a token is in place and the owner says go)

1. `GET /v2/balance` (free) — confirm the token and see the credit / generations.
2. ONE `interpolation-v2` call (about $0.08): the two accepted keyframes either side of the gap, padded onto a common canvas, action
   "walking forward" — then pick the best two of the 14 in-betweens for frames 3-4 (frames 7-8 mirror them), snap, align, and show a
   contact sheet at 1x and 4x next to frames 1-2 and the template. Only then decide whether to spend more (ask before any batch).
3. If the in-betweens will not hold Joe, the second try is `animate-with-skeleton-v3` with a skeleton we compute for the passing pose.
4. Record the result here (style drift, what needed hand work, the cost per usable frame).

## Not done / not known

- No call has been made: every limit above is from the spec text, none is measured. The skeleton-v3 and interpolation response shapes
  (`last_response`) must be read off a real call. Plan names / prices unknown. The MCP tool guide (`/mcp/docs`) is unread.
