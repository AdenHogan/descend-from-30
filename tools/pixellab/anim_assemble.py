#!/usr/bin/env python3
"""JOE'S OTHER ANIMATIONS AS GAME SPRITES (owner 2026-12-07: moving up N / NE, searching, hurt, dying "hunched over, holding their body", death, dead on the floor, crouching down, crouch searching,
crouching to open the pack - "let's see what we can do with our tokens before it's no longer free"; then of the first clips: "too light and bright and not quite what Joe looks like ... they look like fake
versions. Need to stick to the original more", and of a crouch sheet: "problems with the head and face. They look squished, and the hair isn't great").

Builds, from the PAID responses already saved under docs/art_reference/joe_anims_pixellab/ (this script never calls the service and spends nothing), the strips the game plays:

    assets/players/joe_v2/clip_<name>.png   one strip per animation (108 x 108 cells, the same cell, scale and hip column as the walks: tools/pixellab/walk_assemble.py)
    assets/players/joe_v2/clips.json        the numbers: frames, pace, loop or one-shot, how the overlay drives it, the pose key the game asks for
    assets/players/joe_v2/clips_preview.png every strip on grey, to look at

    python3 tools/pixellab/anim_assemble.py            # write them
    python3 tools/pixellab/anim_assemble.py --check    # exit 1 if what is on disk is not what the saved responses build, or a clip fails the ON-MODEL gate, or the gate's own self-test fails

THE ON-MODEL GATE (the owner's "stick to the original", measured): Pixel Lab's skeleton-TEMPLATE clips (`mode: template`: falling-back-death, taking-punch, crouched-walking) re-render the character and came
back 23-37 % of their pixels OFF Joe's palette and 6-16 grey levels brighter than the agreed Joe (mean luminance 109-121 against 103.6) - the "too light and bright ... fake versions". Every PixMiniMax clip
(`mode: pixminimax`, which keeps the stored character) comes back on his palette to the pixel and within 4 of his brightness. `onmodel()` measures a response's RAW frames (before any palette snap) and a build
REFUSES a clip with more than OFF_MAX of its pixels off the palette or a mean luminance further than LUM_MAX from the agreed still's. `selftest()` proves the gate can fail: the retired template death must be refused.

THE HEAD: where the service kept Joe's head (the eyes are two blocks of black the agreed head's eyes can be matched to) the agreed head is laid over it exactly as the run's is (tools/pixellab/joe_gait.py
`pin_head`), which also removes the service's hair noise; a frame whose eyes cannot be matched (or whose pin would delete a shoulder: a head bent between them) keeps the service's own, and the report counts them.
Back views (moving up) have no face to pin and keep what the service drew."""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, '..', '..'))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(REPO, 'tools', 'art'))
import pixellab_client as PL  # noqa: E402
import joe_turnaround as T  # noqa: E402
import walk_test as W  # noqa: E402
import joe_gait as G  # noqa: E402
import back_look as BL  # noqa: E402
import joe_tidy as JT  # noqa: E402
import joe_look as JL  # noqa: E402
import walk_assemble as WA  # noqa: E402
from PIL import Image  # noqa: E402

SRC = os.path.join(REPO, 'docs', 'art_reference', 'joe_anims_pixellab')
OUT = os.path.join(REPO, 'assets', 'players', 'joe_v2')
CELL, SCALE, HIP_COL = WA.CELL, WA.SCALE, WA.HIP_COL
AGREED = os.path.join(REPO, 'assets', 'players', 'joe_v2', 'native_right.png')
OFF_MAX = 0.02                  # the share of a clip's pixels that may be off Joe's palette (every PixMiniMax clip measured 0.00; the template clips 0.23-0.37)
LUM_MAX = 12.0                  # how far a clip's mean luminance may be from the agreed Joe's (PixMiniMax clips: within 4; the template clips: 6-16 brighter, the death 18)

# name = the animation key the overlay plays (a template animation's own name, or a POSE the player script asks for); src = the saved response folder; frames = which of its frames, in order;
# loop / fps; drive "own" = the overlay's own clock (a gait: rate by ground speed when `gait`), "main" = scrubbed by how far the template's animation of that name has got (the pack's kneel, the death);
# pin = lay the agreed head; anchor "settle" = the figure stays on the spot (a walk), "raw" = the service's own placement under ONE offset (a figure that crouches, kneels or falls moves inside its frames).
CLIPS = {
    'walk_up':      {'src': 'walk_n', 'frames': list(range(8)), 'loop': True, 'fps': 12.0, 'drive': 'own', 'pin': False, 'anchor': 'settle',
                     'what': 'moving UP, straight (away from the camera): toward a door, a balcony, a set-back piece'},
    'walk_up_diag': {'src': 'walk_ne', 'frames': list(range(8)), 'loop': True, 'fps': 12.0, 'drive': 'own', 'pin': False, 'anchor': 'settle',
                     'what': 'moving UP and to the right (the engine flips it for the left): the diagonal step toward a door, a flight of stairs'},
    # round 53o (owner 2026-12-09: Joe's stairs walks): the flight of the stair pan, straight up and straight down the screen. `drive: scrub` = the stair pan hands the overlay the exact fraction of the strip for the
    # height climbed, so the feet land on the steps whatever the pace of the pan. MEASURED off the strips: the back view alternates its feet (one pass = TWO steps, `StairPan.STAIRS_BACK_CYCLE_STEPS`); the front view is ONE
    # foot's step (the left knee goes up and down, the right foot only shuffles: one pass = ONE step, `STAIRS_FRONT_CYCLE_STEPS`), so the pan mirrors it on every other step (`STAIRS_FRONT_MIRROR`) and the other foot leads.
    # Frame 0 of a take is the stored character's own still, so a loop is its frames 1-8.
    'stairs_up':    {'src': 'stairs_up', 'frames': list(range(1, 9)), 'loop': True, 'fps': 12.0, 'drive': 'scrub', 'pin': False, 'anchor': 'settle',
                     'what': 'going UP a flight, back view: the knee lifted and the foot placed higher with each stride (scrubbed by the height climbed, a pass of the strip per TWO steps)'},
    'stairs_down':  {'src': 'stairs_down', 'frames': list(range(1, 9)), 'loop': True, 'fps': 12.0, 'drive': 'scrub', 'pin': False, 'anchor': 'settle',
                     'what': 'going DOWN a flight, front view: a careful drop onto each step (scrubbed by the height descended, a pass of the strip per step, mirrored on every other step)'},
    # round 53q (owner 2026-12-10: "the animation for jumping over the balcony at the stairwell, the leap over the bannister next to the staircase. N rotation to move up, grab the top of the bannister and then
    # vault over it, asset, now in NE or NW rotation depending on left or right stairwell, falls down behind the railing ... don't worry yet about the landing animation"): TWO takes, scrubbed by the vault's beats
    # (`StairPan._vault`). `vault_up` is the BACK view (frame 0 = standing, then the arms reach out and up, the spring, the body tipping over sideways to lie horizontal - legs to the right); `vault_over` the BACK
    # THREE-QUARTER view (the engine flips it for the left stairwell, as it flips the climb's NE walk): its first frames (0-3: standing, tipping back) are what `vault_up` already did, so the clip starts at frame 4,
    # the body horizontal with the arms up, and carries it down behind the rail. 'raw' anchoring: the service's own placement under ONE offset (the body rises and tips inside its frames).
    'vault_up':     {'src': 'vault_up', 'frames': list(range(9)), 'loop': False, 'fps': 16.0, 'drive': 'scrub', 'pin': False, 'anchor': 'raw',
                     'what': 'the banister vault, part 1, back view: reach, spring, the body tipping over sideways to horizontal (legs to the right; flipped for the left stairwell)'},
    'vault_over':   {'src': 'vault_over', 'frames': [2, 4, 6, 7, 7], 'loop': False, 'fps': 16.0, 'drive': 'scrub', 'pin': False, 'anchor': 'raw',
                     'what': 'the banister vault, part 2, back three-quarter view: over the top, the body horizontal with the arms up, then dropping (flipped for the left stairwell)'},
    # round 53r (owner 2026-12-10: "Might as well try to tie up the stairs entirely while we're at it eh, and that's the leap"): the vault's LANDING, the one 53q left alone. The view the idle and the crouch
    # are drawn in (south-east): frame 0 standing, 1-2 the knees taking the impact, 2-5 a low squat with a hand touching down and the head up, 6-8 rising to standing. Scrubbed by the pan's touchdown
    # (`StairPan._vault_land`); the agreed head is pinned on every frame (the head is up, the face shows).
    'vault_land':   {'src': 'vault_land', 'frames': list(range(9)), 'loop': False, 'fps': 16.0, 'drive': 'scrub', 'pin': True, 'anchor': 'raw',
                     'what': "the banister vault's LANDING: the knees take the impact, a low squat with a hand down, then straightening up (south-east view; scrubbed by the pan's touchdown)"},
    # round 53s (owner 2026-12-10: "Screw it, do the falling on the arse and getting up to idle. That sounds like a cute animation to have in place. Let's try it"): the landing of a fall that HURTS (the squat above stays for one
    # that does not). The idle's own view (south-east): frame 0 standing, 1 tipping back off his feet (the one frame in the air), 2-5 sitting on the floor with the legs out in front and a hand behind him, 6-7 pulling the
    # legs in and pushing up, 8 standing. Scrubbed by the pan's touchdown (`StairPan._vault_land`). 'raw' placement: the sitting frames rest on the floor row as the service drew them, the tip is a little above it.
    # His FACE on the impact (owner 2026-12-10, after the first look: "If we can change one thing. The eyes when hitting the ground. Should close and have a pained open mouth"): frames 2-3 the cry (eyes shut, the
    # mouth wide open), 4 the cry fading (shut, the mouth open less), 5 a wince (shut, no mouth), 6 on the eyes are open again; 0, 1 and 8 keep the agreed head exactly (`joe_gait.face`, drawn on the pinned head).
    'vault_fall':   {'src': 'vault_fall', 'frames': list(range(9)), 'loop': False, 'fps': 16.0, 'drive': 'scrub', 'pin': True, 'anchor': 'raw',
                     'face': {2: 'yell', 3: 'yell', 4: 'ow', 5: 'shut'},
                     'what': "the banister vault's LANDING when the fall hurts: he tips back and sits down hard on his backside, a hand behind him, then pushes himself up to standing (south-east view; scrubbed by the pan's touchdown)"},
    'grab':         {'src': 'search', 'frames': list(range(1, 9)), 'loop': True, 'fps': 10.0, 'drive': 'own', 'pin': True, 'anchor': 'settle',
                     'what': 'searching a shelf or a drawer, standing: the hand reaches in and out'},
    'dying_idle':   {'src': 'dying_idle', 'frames': list(range(1, 9)), 'loop': True, 'fps': 6.0, 'drive': 'own', 'pin': True, 'anchor': 'settle',
                     'what': 'dying, standing still: hunched, a hand pressed to the stomach, swaying'},
    'dying_walk':   {'src': 'dying_walk', 'frames': list(range(1, 9)), 'loop': True, 'fps': 8.0, 'drive': 'own', 'pin': True, 'anchor': 'settle', 'gait': True,
                     'what': 'dying, moving: hunched, holding the body, staggering with small steps'},
    'crouch_down':  {'src': 'crouch_down', 'frames': list(range(9)), 'loop': False, 'fps': 16.0, 'drive': 'own', 'pin': True, 'anchor': 'raw',
                     'what': 'crouching down from standing (a one-shot; the owner picked this sheet)'},
    'crouch_idle':  {'src': 'crouch_down', 'frames': [8], 'loop': True, 'fps': 1.0, 'drive': 'own', 'pin': True, 'anchor': 'raw',
                     'what': 'crouched and still: the last frame of crouching down, held'},
    'crouch_grab':  {'src': 'crouch_search2', 'frames': list(range(2, 9)), 'loop': True, 'fps': 6.0, 'drive': 'own', 'pin': True, 'anchor': 'raw',
                     'what': 'searching crouched: low, the head up, a hand reaching to the shelf or the floor'},
    # The pack (owner 2026-12-08: "a bit of a jump from crouching to the bag opening ... a frame missing or the transition is not clean" and "when the bag is open Joe moves his arms a lot quickly like doing a
    # choo choo train motion ... too quick"): the old kneel and the old open pack were two SEPARATE generations (every open frame differed 56-83 % from the kneel's last) and the open one was a loop that
    # popped by 72 % at its seam, 6 fps, "both hands moving up and down". Now ONE take (`pack_calm2`: the descent, then a slow sort with the head up) is cut in two where the body is already kneeling: the kneel is
    # its frames 0-3 and the open pack its frames 3-8 played forwards and back (a ping-pong, so its seam is an ordinary neighbouring step) at 4 fps - the join is the SAME picture.
    'pack_kneel':   {'src': 'pack_calm2', 'frames': [0, 1, 2, 3], 'loop': False, 'fps': 12.0, 'drive': 'scrub', 'pin': True, 'anchor': 'raw',
                     'what': 'kneeling to open the pack: scrubbed by how far into the kneel the player is (stand, a step back, the lowering, kneeling: the first four frames of one take)'},
    'pack_open':    {'src': 'pack_calm2', 'frames': [3, 4, 5, 6, 7, 8, 7, 6, 5, 4], 'loop': True, 'fps': 4.0, 'drive': 'own', 'pin': True, 'anchor': 'raw', 'calm': True,
                     'what': 'kneeling at the open pack: calm, a slow sort (frames 3-8 of the take and back; frame 3 is where the kneel ends)'},
    # Searching (owner 2026-12-08: "when searching Joe has this motion with his hand that frankly looks like he is jerking it. It should look like scavenging, and I think for this, rotating to NW/NE would be
    # preferable rather than having Joe seemingly always look forward toward the player"): the same search in the BACK THREE-QUARTER view (north-east; the engine flips it for the left, toward the node), at half
    # the pace of the old one. `loop_from` 3: the first three frames (standing, the reach starting, the arms out) play once when the search starts, then frames 3-8 and back loop. The crouched one needs no
    # intro (Joe is already crouched when it starts).
    'grab_up':      {'src': 'search_ne', 'frames': [0, 1, 2, 3, 4, 5, 6, 7, 8, 7, 6, 5, 4], 'loop': True, 'loop_from': 3, 'fps': 5.0, 'drive': 'own', 'pin': False, 'anchor': 'raw', 'calm': True,
                     'what': 'searching a shelf or a drawer, standing, turned toward it: reaches out, then feels slowly along (back three-quarter view; flipped for the left)'},
    'crouch_grab_up': {'src': 'crouch_search_ne', 'frames': [3, 4, 5, 6, 7, 8, 7, 6, 5, 4], 'loop': True, 'fps': 4.0, 'drive': 'own', 'pin': False, 'anchor': 'raw', 'calm': True,
                       'what': 'searching a low shelf or the floor, crouched, turned toward it (back three-quarter view; flipped for the left)'},
    'crouch_walk':  {'src': 'crouch_walk2', 'frames': list(range(3, 9)), 'loop': True, 'fps': 8.0, 'drive': 'own', 'pin': True, 'anchor': 'settle', 'gait': True,
                     'what': 'creeping along in a crouch: a hunched, bent-kneed step (frames 3-8 of the clip close the loop as cleanly as its own neighbours do)'},
    'hurt':         {'src': 'hurt2', 'frames': [1, 2, 4, 5, 6, 7, 8], 'loop': True, 'fps': 12.0, 'drive': 'main', 'pin': True, 'anchor': 'raw',
                     'what': 'hurt: the torso jerks back and to the side and settles (frame 3 of the clip, a streak of hair across the screen, is left out)'},
    # The first Pixel Lab death ('death': falls over BACKWARDS, arms flung out) was rejected by the owner 2026-12-07: "I like how the temp asset dies, where it falls to its knees then keels over and falls
    # forward on the floor. It's simple, not dramatic, and brutal." The second (`death_f`, the EAST / profile view) was that fall, but the owner asked for it to start in the SOUTH-EAST rotation instead:
    # "it would be better if it starts with Joe/player still in the SW/SE rotation rather than E/W. Visually it would look better and match the idle." This is that (`death_f_se`, the same wording, the
    # south-east view): frame 0 is Joe standing in the idle's own three-quarter pose, so the fall begins exactly where the idle stood; then the knees buckle, a drop onto the knees, a topple forward and a
    # body flat on its face, head to the right. The template's own death (10 frames at 7 fps) keeps the timing - this strip is scrubbed by how far the template's has got, which the script's DEATH_BEAT agrees with.
    'death':        {'src': 'death_f_se', 'frames': list(range(0, 9)), 'loop': False, 'fps': 7.0, 'drive': 'main', 'pin': False, 'anchor': 'raw', 'ground': 'frame',
                     'what': 'death, the template\'s way, from the idle\'s own south-east pose: the knees buckle, a drop onto the knees, a topple forward and a body flat on its face, head to the right; the last frame is the body on the floor'},
}
# THE CALM GATE (round 53i; owner: "the transition is not clean", "moves his arms a lot quickly like doing a choo choo train", "like he is jerking it"). Two measures on the built CELLS, in percent of the
# pixels solid in either of two neighbouring frames that differ (a position shift counts: it is what the eye sees):
#   JOIN_MAX  a clip that carries on from another (`JOINS`: the kneel's last frame is where the open pack starts) may differ from it by at most this much - the old pair differed 56-83 %, the new one is the
#             same picture;
#   RATE_MAX  the fastest change a `calm` clip makes in its LOOP (its seam included) times its pace, % of the picture a second: the refused open pack peaked at 432 (72 % at its seam, 6 fps) and the refused
#             search at 410 (41 % a step at 10 fps); the calm ones peak at 60-165.
# `LEGACY` keeps the refused clips' own recipes (built from the responses that are still on disk) so the self-test can show the gate FAILS them.
JOINS = [('pack_kneel', 'pack_open')]
MUST_BE_CALM = ('pack_open', 'grab_up', 'crouch_grab_up')           # the clips the owner's notes are about: the table must keep them under the gate
JOIN_MAX = 8.0
RATE_MAX = 200.0
LEGACY = {
    'pack_kneel_refused': {'src': 'pack_kneel', 'frames': list(range(9)), 'loop': False, 'fps': 12.0, 'drive': 'scrub', 'pin': True, 'anchor': 'raw'},
    'pack_open_refused':  {'src': 'pack_open2', 'frames': list(range(1, 9)), 'loop': True, 'fps': 6.0, 'drive': 'own', 'pin': True, 'anchor': 'raw'},
    'grab_refused':       {'src': 'search', 'frames': list(range(1, 9)), 'loop': True, 'fps': 10.0, 'drive': 'own', 'pin': True, 'anchor': 'settle'},
}
# STRAY SPECKS (round 53p; owner 2026-12-09, of Joe going up the stairs: "on the left between the arm and torso, there is some blue appearing ... maybe three or four frames in that N rotation animation"):
# the service sometimes draws a few jeans-blue pixels where Joe has none - here the top of the slit between the left arm and the torso (frames 0 and 2) and a speck at the side of the neck (frame 7) - and the
# palette snap KEEPS them (that blue is on Joe's palette), so neither the on-model gate nor a glance at the sheet catches them. `STRAYS` lists them per clip: (frame, (x0, y0, x1, y1) in the 108 x 108 CELL,
# inclusive); `fix_strays` erases each to transparent after asserting that EVERY pixel of its box is opaque blue (a changed source or scale fails loudly, never paints over something else); `stray_problems`
# is the gate: after the erasing, a blue component of at most STRAY_MAX pixels that touches no other blue and sits STRAY_ABOVE rows or more above the figure's lowest pixel (jeans are at the feet) REFUSES the build.
STRAYS = {
    'stairs_up': [(0, (42, 66, 43, 67)), (2, (44, 55, 45, 61)), (7, (47, 41, 48, 42))],
}
# ...and `FILLS` (round 53q, the banister vault: two specks UNDER THE CHIN of the horizontal body, between the head and the collar, where a hole would show the scene through the figure): (frame, box, n) - the box
# holds exactly n opaque blue pixels (a speck is not a rectangle; a changed source or scale fails loudly), and each is painted with the commonest opaque non-blue colour of the ring around the box instead of erased.
FILLS = {
    'vault_up': [(7, (42, 33, 45, 35), 6), (8, (40, 31, 41, 32), 4)],
}
STRAY_MAX = 40
STRAY_ABOVE = 14
GREY = (122, 122, 122, 255)


# (round 70b, the owner of the stiff one: "needs to be a bit more organic": his drop over the rail is his take in the cast's own order)
ELSEWHERE = {'vault_over': os.path.join(REPO, 'docs', 'art_reference', 'cast_pixellab', 'joe', 'vault_over_n')}


def load_response(src):
    path = os.path.join(ELSEWHERE.get(src, os.path.join(SRC, src)), 'response.json')
    if not os.path.exists(path):
        return None
    return json.load(open(path, encoding='utf-8'))


def raw_frames(resp):
    return [PL.from_b64(i) for i in G.image_list(resp)]


def _lum(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def agreed_luminance():
    img = Image.open(AGREED).convert('RGBA')
    px = img.load()
    vals = [_lum(px[x, y]) for y in range(img.height) for x in range(img.width) if px[x, y][3] >= 128]
    return sum(vals) / len(vals)


def onmodel(frames):
    """(off-palette share, mean luminance, agreed luminance) of RAW frames: how far the service's own drawing is from the agreed Joe, before any palette snap can hide it."""
    letters = G._letters()
    n = off = 0
    tot = 0.0
    for f in frames:
        px = f.load()
        for y in range(f.height):
            for x in range(f.width):
                p = px[x, y]
                if p[3] >= 128:
                    n += 1
                    tot += _lum(p)
                    if p[:3] not in letters:
                        off += 1
    return off / max(1, n), tot / max(1, n), agreed_luminance()


def onmodel_problem(frames, label):
    """'' when the frames are on-model, else the sentence saying why not."""
    off, lum, ref = onmodel(frames)
    if off > OFF_MAX:
        return '%s: %.0f %% of its pixels are off Joe\'s palette (limit %.0f %%): the service re-drew the character (template mode?)' % (label, off * 100, OFF_MAX * 100)
    if abs(lum - ref) > LUM_MAX:
        return '%s: mean luminance %.1f against the agreed Joe\'s %.1f (limit %.0f): too light / too dark to be Joe' % (label, lum, ref, LUM_MAX)
    return ''


def prepare(spec, resp):
    """The clip's frames, in order: palette-snapped, the agreed head pinned where it fits. Returns (frames, pinned count, unpinned frame numbers)."""
    pal = T.palette()
    raw = raw_frames(resp)
    faces = spec.get('face') or {}                # {clip frame: a key of joe_gait.FACES}: the agreed head's expression on the frames whose story needs one (round 53s)
    out, pinned, kept = [], 0, []
    for i in spec['frames']:
        f = T.snap(raw[i], pal)
        pinned_here = False
        if spec['pin']:
            try:
                f, _rep = G.pin_head(f)
                pinned += 1
                pinned_here = True
            except ValueError:
                kept.append(i)                    # the eyes cannot be matched, or a head bent between the shoulders: this frame keeps the service's own head
        state = faces.get(len(out))
        if state:
            if not pinned_here:
                raise SystemExit('REFUSED (the face): frame %d of %s is meant to carry the face %r, but the agreed head could not be pinned on it (a face is only ever drawn on the agreed head)' % (len(out), spec['src'], state))
            f = G.face(f, state)
        out.append(f)
    return out, pinned, kept


def snapped_ref(resp):
    """The source's own frame 0 (the figure standing at rest), palette-snapped: where a crouch, a kneel or a fall is anchored."""
    return T.snap(raw_frames(resp)[0], T.palette())


def cells_raw(frames, ref, ground='clip'):
    """The service's own placement under ONE offset for the whole clip: the hip column from `ref` (the source's own frame 0, the figure STANDING, so a crouch, a kneel or a fall lands where the idle stood),
    the lowest row of the whole clip on the cell's bottom row. A figure that crouches, kneels or falls moves INSIDE its frames, so nothing is re-centred per frame.
    `ground` 'frame' puts EACH frame's own lowest row on the bottom row instead: for a clip in which some part of the body is on the floor in every frame (a fall to the knees and onto the face), where the
    service draws a lying body a few pixels lower than the standing boots and one offset for the whole clip would hold the kneeling frames in the air."""
    hip = W.upper_centre(ref) + 0.5
    ox = int(round(HIP_COL - hip * SCALE))
    bigs = [f.resize((int(round(f.width * SCALE)),) * 2, Image.NEAREST) for f in [ref] + list(frames)]
    low = max(WA.solid_rows(b)[1] for b in bigs)
    oy = (CELL - 1) - low
    out = []
    for i, big in enumerate(bigs[1:]):
        cell = Image.new('RGBA', (CELL, CELL), (0, 0, 0, 0))
        cell.paste(big, (ox, (CELL - 1) - WA.solid_rows(big)[1] if ground == 'frame' else oy), big.getchannel('A'))
        before = sum(1 for v in big.getchannel('A').tobytes() if v >= 128)
        after = sum(1 for v in cell.getchannel('A').tobytes() if v >= 128)
        assert before == after, 'frame %d: the figure is cut by the cell (%d of %d pixels kept)' % (i, after, before)
        out.append(cell)
    return out, ox, oy


CARRIES_ON = {'vault_over': 'vault_up'}                                      # {a clip: the one it takes over from in mid-air}: two takes, each drawn at a height of its own


def middle_row(cell):
    box = cell.getchannel('A').point(lambda v: 255 if v >= 128 else 0)
    rows = [sum(1 for v in box.crop((0, y, box.width, y + 1)).tobytes() if v) for y in range(box.height)]
    return sum(y * n for y, n in enumerate(rows)) / float(max(1, sum(rows)))


def carried_on(cells, last):
    """The clip's first frame raised to where the last one of the clip before it left the body, the next two eased back to where they were drawn (the fall gathers from there): no drop between two takes."""
    gap, out = middle_row(cells[0]) - middle_row(last), []
    for i, c in enumerate(cells):
        up = max(0, min(int(round(gap * (1.0 - i / 3.0))) if i < 3 else 0, c.getbbox()[1] - 1))
        if i == len(cells) - 1: up = c.getbbox()[3] - c.height             # the last as low as its cell lets it be: wholly behind the rail before the strip ends (stair_transition_test)
        moved = Image.new('RGBA', c.size, (0, 0, 0, 0)); moved.paste(c, (0, -up)); out.append(moved)
    return out


def step_pct(a, b):
    """How much two cells differ: the share (0-100) of the pixels solid in EITHER that are solid in one only or a different colour in both."""
    pa, pb = a.convert('RGBA').tobytes(), b.convert('RGBA').tobytes()
    either = changed = 0
    for i in range(0, len(pa), 4):
        sa, sb = pa[i + 3] >= 128, pb[i + 3] >= 128
        if not (sa or sb):
            continue
        either += 1
        if sa != sb or abs(pa[i] - pb[i]) + abs(pa[i + 1] - pb[i + 1]) + abs(pa[i + 2] - pb[i + 2]) > 30:
            changed += 1
    return 100.0 * changed / either if either else 0.0


def motion(cells, fps, loop, loop_from=0):
    """The change from frame to frame of the part of a clip that REPEATS (all of it, or from `loop_from` on), the seam from its last frame back to its first included: (the steps, their peak, peak x pace)."""
    part = cells[loop_from:] if loop else cells
    steps = [step_pct(a, b) for a, b in zip(part, part[1:])]
    if loop and len(part) > 1:
        steps.append(step_pct(part[-1], part[0]))
    peak = max(steps) if steps else 0.0
    return steps, peak, peak * fps


def build_cells(spec, resp):
    """One clip's cells: (cells, ox, oy, pinned, kept, frames)."""
    frames, pinned, kept = prepare(spec, resp)
    for n in BL.STRIPS:
        if n.startswith('clip_') and CLIPS.get(n[5:]) is spec: frames = [BL.better(f.convert('RGBA'), 'joe', n) for f in frames]      # (turned away: the far shoulder slopes)
    if spec['anchor'] == 'settle':
        frames = W.settle(frames)
        cells, ox, oy = WA.cell_frames(frames)
    else:
        cells, ox, oy = cells_raw(frames, snapped_ref(resp), spec.get('ground', 'clip'))
    return cells, ox, oy, pinned, kept, frames


def calm_problems(built, specs=None):
    """What the calm gate refuses, as a list of sentences. `built` = {clip name: cells}; `specs` the table they came from (default CLIPS): a `calm` clip's loop is no faster than RATE_MAX, and a clip that
    carries on from another (JOINS) starts where the other ends."""
    specs = specs or CLIPS
    out = []
    for name, spec in specs.items():
        if spec.get('calm') and name in built:
            _steps, peak, rate = motion(built[name], spec['fps'], spec['loop'], spec.get('loop_from', 0))
            if rate > RATE_MAX:
                out.append('%s moves too fast: its loop changes %.0f %% of the picture in a step at %.1f fps = %.0f %% a second (the limit is %.0f)' % (name, peak, spec['fps'], rate, RATE_MAX))
    for a, b in JOINS:
        if a in built and b in built:
            j = step_pct(built[a][-1], built[b][0])
            if j > JOIN_MAX:
                out.append('%s does not carry on from %s: its first frame differs from the other\'s last by %.0f %% (the limit is %.0f)' % (b, a, j, JOIN_MAX))
    return out


def _blue(p):
    """An opaque pixel of the jeans' family (a clearly blue one: every jeans tone of Joe's palette, nothing of the jacket, the skin or the hair)."""
    return p[3] >= 128 and p[2] > p[0] + 35 and p[2] > p[1] + 8


def blue_specks(cell):
    """The stray blue specks of ONE cell: [(pixels, (x0, y0, x1, y1))] - 8-connected blue components of at most STRAY_MAX pixels whose lowest row is STRAY_ABOVE or more rows above the figure's lowest pixel."""
    w, h = cell.size
    px = cell.convert('RGBA').load()
    blue = {(x, y) for y in range(h) for x in range(w) if _blue(px[x, y])}
    low = max((y for y in range(h) for x in range(w) if px[x, y][3] >= 128), default=-1)
    out, seen = [], set()
    for start in sorted(blue):
        if start in seen:
            continue
        comp, stack = [], [start]
        seen.add(start)
        while stack:
            x, y = stack.pop()
            comp.append((x, y))
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    n = (x + dx, y + dy)
                    if n in blue and n not in seen:
                        seen.add(n)
                        stack.append(n)
        xs, ys = [p[0] for p in comp], [p[1] for p in comp]
        if len(comp) <= STRAY_MAX and max(ys) <= low - STRAY_ABOVE:
            out.append((len(comp), (min(xs), min(ys), max(xs), max(ys))))
    return out


def stray_problems(built):
    """What the stray-speck gate refuses, as a list of sentences. `built` = {clip name: cells}."""
    out = []
    for name, cells in built.items():
        for i, cell in enumerate(cells):
            for n, box in blue_specks(cell):
                out.append('%s frame %d: a stray blue speck of %d px at x%d-%d y%d-%d (jeans are at the feet: erase it by listing it in STRAYS (or paint it over in FILLS), or look at the frame)' % (name, i, n, box[0], box[2], box[1], box[3]))
    return out


def fix_strays(name, cells):
    """The clip's cells with its listed stray specks erased (copies: the input is untouched). A box that is not wholly opaque blue refuses the build."""
    fixed = list(cells)
    for frame, (x0, y0, x1, y1) in STRAYS.get(name, []):
        cell = fixed[frame].copy()
        px = cell.load()
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if not _blue(px[x, y]):
                    raise SystemExit('REFUSED (the stray list): %s frame %d, x%d y%d is %s, not opaque blue - the source or the scale changed; look at the frame and fix STRAYS' % (name, frame, x, y, px[x, y]))
                px[x, y] = (0, 0, 0, 0)
        fixed[frame] = cell
    for frame, (x0, y0, x1, y1), n in FILLS.get(name, []):
        cell = fixed[frame].copy()
        px = cell.load()
        mine = [(x, y) for y in range(y0, y1 + 1) for x in range(x0, x1 + 1) if _blue(px[x, y])]
        if len(mine) != n:
            raise SystemExit('REFUSED (the fill list): %s frame %d: x%d-%d y%d-%d holds %d opaque blue pixels, not the %d listed - the source or the scale changed; look at the frame and fix FILLS' % (name, frame, x0, x1, y0, y1, len(mine), n))
        ring = {}
        for y in range(y0 - 1, y1 + 2):
            for x in range(x0 - 1, x1 + 2):
                if x0 <= x <= x1 and y0 <= y <= y1:
                    continue
                p = px[x, y]
                if p[3] >= 128 and not _blue(p):
                    ring[p] = ring.get(p, 0) + 1
        if not ring:
            raise SystemExit('REFUSED (the fill list): %s frame %d: nothing opaque and not blue around x%d-%d y%d-%d to paint with' % (name, frame, x0, x1, y0, y1))
        paint = max(sorted(ring), key=lambda c: ring[c])
        for x, y in mine:
            px[x, y] = paint
        fixed[frame] = cell
    return fixed


def build():
    """Everything this script writes: {file name: PIL image or JSON-able dict}, and the report lines."""
    files, meta, report, strips, built = {}, {}, [], [], {}
    for name, spec in CLIPS.items():
        resp = load_response(spec['src'])
        if resp is None:
            report.append('%-13s SKIPPED: no saved response for %s' % (name, spec['src']))
            continue
        problem = onmodel_problem(raw_frames(resp), spec['src'])
        if problem:
            raise SystemExit('REFUSED (the on-model gate): ' + problem)
        cells, ox, oy, pinned, kept, frames = build_cells(spec, resp)
        cells = fix_strays(name, cells)
        if name in CARRIES_ON:
            cells = carried_on(cells, built[CARRIES_ON[name]][-1])
        built[name] = cells
        fname = 'clip_%s.png' % name
        files[fname] = WA.strip(cells)
        strips.append(files[fname])
        entry = {'file': fname, 'what': spec['what'], 'source': spec['src'], 'source_frames': spec['frames'], 'job': resp.get('id'), 'frames': len(frames), 'fps': spec['fps'],
                 'loop': spec['loop'], 'drive': spec['drive'], 'pinned': pinned, 'offset': [ox, oy]}
        if spec.get('loop_from'):
            entry['loop_from'] = int(spec['loop_from'])               # the first frames play once (an intro), then the rest loops
        if spec.get('face'):
            entry['faces'] = {str(k): v for k, v in sorted(spec['face'].items())}      # which frames carry an expression of their own (`joe_gait.FACES`)
        if spec.get('gait'):
            step = max(G.foot_spread(f) for f in frames)
            entry['step_native'] = step
            entry['design_speed'] = round(WA.STEPS_PER_LOOP * step * SCALE * spec['fps'] / len(frames), 1)
        meta[name] = entry
        report.append('%-13s %d frames at %4.1f fps %-7s %-4s head pinned on %d of %d frames%s' % (
            name, len(frames), spec['fps'], 'loop' if spec['loop'] else 'once', spec['drive'], pinned, len(frames) if spec['pin'] else 0,
            ('  (kept the service\'s own head on frames %s)' % kept) if kept else ''))
        if spec.get('face'):
            report.append('%-13s the face drawn on frames %s' % (name, ', '.join('%d (%s)' % (k, v) for k, v in sorted(spec['face'].items()))))
        if STRAYS.get(name):
            report.append('%-13s erased %d stray blue specks (frames %s)' % (name, len(STRAYS[name]), ', '.join(str(f) for f, _b in STRAYS[name])))
        if FILLS.get(name):
            report.append('%-13s painted over %d stray blue specks (frames %s)' % (name, len(FILLS[name]), ', '.join(str(f) for f, _b, _n in FILLS[name])))
    problems = stray_problems(built)
    if problems:
        raise SystemExit('REFUSED (the stray-speck gate): ' + '; '.join(problems))
    problems = calm_problems(built)
    if problems:
        raise SystemExit('REFUSED (the calm gate): ' + '; '.join(problems))
    for name, spec in CLIPS.items():
        if spec.get('calm') and name in built:
            _steps, peak, rate = motion(built[name], spec['fps'], spec['loop'], spec.get('loop_from', 0))
            report.append('%-13s calm: the loop changes at most %.0f %% a step = %.0f %% a second (the limit is %.0f)' % (name, peak, rate, RATE_MAX))
    for a, b in JOINS:
        if a in built and b in built:
            report.append('%-13s joins %s: its first frame differs from the other\'s last by %.1f %% (the limit is %.0f)' % (b, a, step_pct(built[a][-1], built[b][0]), JOIN_MAX))
    prev = Image.new('RGBA', (max(s.width for s in strips), CELL * len(strips)), GREY)
    for r, s in enumerate(strips):
        prev.alpha_composite(s, (0, r * CELL))
    files['clips_preview.png'] = prev
    files['clips.json'] = {'cell': [CELL, CELL], 'scale': SCALE, 'hip_column': HIP_COL, 'facing': 'right', 'clips': meta,
                           'note': 'name = the animation the overlay plays: a template animation\'s own name (grab, crouch_idle, pack_kneel, pack_open, hurt, death ...) or a POSE the player script asks for '
                                   '(walk_up, walk_up_diag, dying_idle, dying_walk, crouch_down, crouch_grab). drive "main" = scrubbed by the template animation of the same name; "own" = its own clock '
                                   '(a gait, `design_speed`, is played at |velocity| / that). All frames face RIGHT; the engine flips them for left.'}
    for k, v in files.items():
        if k.endswith('.png') and 'preview' not in k: files[k] = JT.tidy(v)          # (the stray tuft)
    return files, report


def selftest():
    """The gate must be able to FAIL: the retired template death is refused, a PixMiniMax clip passes. Exit code 0 = fine."""
    bad = []

    def check(cond, label):
        print('  %s  %s' % ('PASS' if cond else 'FAIL', label))
        if not cond:
            bad.append(label)

    template = load_response('death_t')
    good = load_response('search')
    if template is None or good is None:
        print('  FAIL  the saved responses the self-test needs are missing (death_t, search)')
        return 1
    check(onmodel_problem(raw_frames(template), 'death_t') != '', 'the template-mode death is REFUSED (the gate can fail)')
    check(onmodel_problem(raw_frames(good), 'search') == '', 'a PixMiniMax clip (search) passes')
    t_off, t_lum, ref = onmodel(raw_frames(template))
    g_off, g_lum, _ = onmodel(raw_frames(good))
    check(t_off > OFF_MAX and abs(t_lum - ref) > LUM_MAX, 'the template death fails BOTH measures (%.0f %% off the palette, luminance %.1f against %.1f)' % (t_off * 100, t_lum, ref))
    check(g_off <= OFF_MAX and abs(g_lum - ref) <= LUM_MAX, 'the PixMiniMax clip passes both (%.0f %% off, luminance %.1f)' % (g_off * 100, g_lum))
    for name, spec in CLIPS.items():
        if spec['src'].endswith('_t'):
            check(False, '%s is built from a template-mode clip (%s)' % (name, spec['src']))
    # THE CALM GATE CAN FAIL: the clips the owner refused (2026-12-08), rebuilt from the responses still on disk, put through `calm_problems` as the table's own names
    old_cells, specs = {}, {}
    for name, spec in LEGACY.items():
        resp = load_response(spec['src'])
        if resp is None:
            check(False, 'the saved response of the refused clip %s (%s) is missing' % (name, spec['src']))
            continue
        old_cells[name] = build_cells(spec, resp)[0]
    if len(old_cells) == len(LEGACY):
        built = {'pack_kneel': old_cells['pack_kneel_refused'], 'pack_open': old_cells['pack_open_refused'], 'grab_up': old_cells['grab_refused']}
        specs = {'pack_open': dict(LEGACY['pack_open_refused'], calm=True), 'grab_up': dict(LEGACY['grab_refused'], calm=True)}
        found = calm_problems(built, specs)
        check(len(found) == 3, 'the refused open pack, the refused search and the refused kneel-to-open join are ALL refused by the calm gate (%d problems: %s)' % (len(found), ' | '.join(x[:70] for x in found)))
        _s, peak, rate = motion(built['pack_open'], 6.0, True)
        check(rate > RATE_MAX and rate > 2 * motion(build_cells(CLIPS['pack_open'], load_response('pack_calm2'))[0], CLIPS['pack_open']['fps'], True)[2],
              'the refused open pack is far over the limit (%.0f %% a second at its peak) and well over twice the calm one' % rate)
        j_old = step_pct(built['pack_kneel'][-1], built['pack_open'][0])
        check(j_old > 4 * JOIN_MAX, 'the refused pair\'s join was a jump (%.0f %% of the picture differs; the limit is %.0f)' % (j_old, JOIN_MAX))
    # the loop's SEAM is measured (a strip whose every step is small but whose last frame is far from its first), and the clips under the owner's notes are held to the gate
    synth = []
    for k in range(6):
        im = Image.new('RGBA', (30, 10), (0, 0, 0, 0))
        for x in range(k, k + 10):
            for y in range(10):
                im.putpixel((x, y), (200, 100, 50, 255))
        synth.append(im)
    _s, seam_on, _r = motion(synth, 4.0, True)
    _s, seam_off, _r = motion(synth, 4.0, False)
    check(seam_on > 3 * seam_off, 'the loop measure includes the seam back to the first frame (%.0f %% against %.0f %% without it)' % (seam_on, seam_off))
    check(set(MUST_BE_CALM) >= {'pack_open', 'grab_up', 'crouch_grab_up'}, 'the calm gate is REQUIRED of the open pack, the standing search and the crouched search')
    for n in MUST_BE_CALM:
        check(CLIPS.get(n, {}).get('calm') is True, '%s is held to the calm gate' % n)
    # THE STRAY-SPECK GATE CAN FAIL (round 53p): the real defect it was written for, one synthetic speck it must flag, and three blue things it must leave alone
    climb = load_response(CLIPS['stairs_up']['src'])
    if climb is None:
        check(False, 'the saved response of the climb (stairs_up) is missing')
    else:
        raw = build_cells(CLIPS['stairs_up'], climb)[0]
        found = stray_problems({'stairs_up': raw})
        check(len(found) == len(STRAYS['stairs_up']) and all(('frame %d:' % f) in found[k] for k, (f, _b) in enumerate(STRAYS['stairs_up'])),
              'the climb strip as the service drew it is REFUSED for exactly its listed specks (%d found, %d listed)' % (len(found), len(STRAYS['stairs_up'])))
        check(stray_problems({'stairs_up': fix_strays('stairs_up', raw)}) == [], 'the climb strip with them erased has none')
    # ...and the FILL list (round 53q, the vault's climb): refused for exactly its listed specks as drawn, clean once they are painted over, and a list whose counts no longer match the art is refused
    vault = load_response(CLIPS['vault_up']['src'])
    if vault is None:
        check(False, 'the saved response of the vault climb (vault_up) is missing')
    else:
        raw = build_cells(CLIPS['vault_up'], vault)[0]
        found = stray_problems({'vault_up': raw})
        check(len(found) == len(FILLS['vault_up']) and all(('frame %d:' % f) in found[k] for k, (f, _b, _n) in enumerate(FILLS['vault_up'])),
              'the vault climb as the service drew it is REFUSED for exactly its listed specks (%d found, %d listed)' % (len(found), len(FILLS['vault_up'])))
        check(stray_problems({'vault_up': fix_strays('vault_up', raw)}) == [], 'the vault climb with them painted over has none')
        saved_fills = FILLS['vault_up']
        FILLS['vault_up'] = [(f, b, n + 1) for f, b, n in saved_fills]
        try:
            fix_strays('vault_up', raw)
            refused = False
        except SystemExit:
            refused = True
        FILLS['vault_up'] = saved_fills
        check(refused, 'a fill list whose pixel counts no longer match the art is REFUSED (the source or the scale changed)')

    def figure(blue_boxes):
        im = Image.new('RGBA', (CELL, CELL), (0, 0, 0, 0))
        for y in range(40, 100):
            for x in range(40, 70):
                im.putpixel((x, y), (118, 104, 58, 255))                    # the jacket
        for y in range(92, 107):
            for x in range(44, 66):
                im.putpixel((x, y), (60, 90, 140, 255))                     # the jeans, at the feet
        for x0, y0, x1, y1 in blue_boxes:
            for y in range(y0, y1 + 1):
                for x in range(x0, x1 + 1):
                    im.putpixel((x, y), (118, 154, 208, 255))
        return im
    check(len(blue_specks(figure([(30, 50, 31, 55)]))) == 1, 'a 2 x 6 blue speck far above the feet is a stray (the gate can fail)')
    check(blue_specks(figure([(43, 50, 43, 92)])) == [], 'blue that runs down to the jeans is the jeans, not a speck')
    check(blue_specks(figure([(30, 50, 39, 59)])) == [], 'a blue patch of 100 px is too big to be a speck')
    check(blue_specks(figure([(30, 96, 31, 97)])) == [], 'a small blue patch beside the feet is where jeans are')
    # THE FACE (round 53s) CAN FAIL: the fall's impact frames carry the agreed head's expression and exactly the face's own pixels differ from the pinned head; every other frame keeps the agreed head as the pin laid it
    fall = load_response(CLIPS['vault_fall']['src'])
    if fall is None:
        check(False, 'the saved response of the backside fall (vault_fall) is missing')
    else:
        faces = CLIPS['vault_fall'].get('face') or {}
        plain, _p, _k = prepare(dict(CLIPS['vault_fall'], face={}), fall)
        faced, _p, _k = prepare(CLIPS['vault_fall'], fall)
        check(len(faces) >= 3 and all(k in range(len(plain)) for k in faces) and 0 not in faces and len(plain) - 1 not in faces,
              'the backside fall draws a face on %d of its %d frames, never on the first and last (they are the idle\'s own standing head, for a hand-over without a jump)' % (len(faces), len(plain)))
        bare = [k for k in range(len(plain)) if k not in faces]
        check(all(plain[k].tobytes() == faced[k].tobytes() for k in bare), 'the %d frames with no face of their own carry the agreed head exactly as the pin laid it' % len(bare))
        for k, state in sorted(faces.items()):
            ea = G.eye_anchor(plain[k])
            fs = G.FACES[state]
            want = {(ea[0] + bx + dx, ea[1]) for bx in G.FACE_EYE_X for dx in (0, 1)} if fs['eyes'] == 'shut' else set()
            if fs['mouth']:
                mx, mw, mh = fs['mouth']
                want |= {(ea[0] + mx + dx, ea[1] + G.FACE_MOUTH_ROW + dy) for dy in range(mh) for dx in range(mw)}
            pa, pb = plain[k].load(), faced[k].load()
            got = {(x, y) for y in range(plain[k].height) for x in range(plain[k].width) if pa[x, y] != pb[x, y]}
            check(got == want and len(want) > 0, 'frame %d (%s): exactly the face\'s own %d pixels changed (%d did), nothing else of the head or the body' % (k, state, len(want), len(got)))
            black = sum(1 for (x, y) in want if pb[x, y][:3] == (0, 0, 0))
            lids = sum(1 for (x, y) in want if y == ea[1] and pb[x, y][:3] == (240, 216, 190))
            check(lids == (4 if fs['eyes'] == 'shut' else 0) and black == (len(want) - lids), 'frame %d (%s): the eyes are shut (the %d upper-row pixels are skin) and the mouth is pure black (%d pixels)' % (k, state, lids, black))
        # the refusals: a face is never drawn on a head the pin did not lay
        def refused(img, state='yell'):
            try:
                G.face(img, state)
                return False
            except ValueError:
                return True
        k0 = min(faces) if faces else 0
        check(refused(Image.new('RGBA', plain[k0].size, (0, 0, 0, 0))), 'no face on an empty frame (no eyes to find)')
        hair = plain[k0].copy()
        ea = G.eye_anchor(hair)
        hair.putpixel((ea[0] + 2, ea[1] + G.FACE_MOUTH_ROW), (118, 104, 58, 255))               # the jacket's colour where the mouth would go
        check(refused(hair), 'no mouth onto anything but the face\'s skin (the jacket\'s colour under the eyes refuses the face)')
        moved = plain[k0].copy()
        for dy in (0, 1):
            for dx in (0, 1):
                moved.putpixel((ea[0] + 4 + dx, ea[1] + dy), (240, 216, 190, 255))             # the right eye taken off its place...
        for dy in (0, 1):
            for dx in (0, 1):
                moved.putpixel((ea[0] + 5 + dx, ea[1] + dy), (0, 0, 0, 255))                    # ...and put back one column along
        check(G.eye_anchor(moved) is not None and refused(moved), 'no face on a head whose eyes are not where the agreed head has them (they are still two blocks of black, one column out)')
        try:
            prepare(dict(CLIPS['vault_fall'], pin=False), fall)
            unpinned = False
        except SystemExit:
            unpinned = True
        check(unpinned, 'a frame the agreed head was not pinned on is REFUSED a face (the build stops)')
    return 1 if bad else 0


def main(argv):
    check = '--check' in argv
    files, report = build()
    stale = []
    for name, obj in files.items():
        path = os.path.join(OUT, name)
        if isinstance(obj, dict):
            ok = os.path.exists(path) and json.load(open(path, encoding='utf-8')) == json.loads(json.dumps(obj))
            if not check:
                with open(path, 'w', encoding='utf-8') as fh:
                    json.dump(obj, fh, indent=1)
        else:
            ok = JL.same(name, obj)
            if not check:
                JL.save(name, obj)
        if not ok:
            stale.append(name)
    # a clip taken out of the table must not leave its strip (or its Godot .import) behind: the overlay loads whatever clips.json names, but a stray file is still an asset nobody can account for
    def built(f):
        return (f[:-len('.import')] if f.endswith('.import') else f) in files
    orphans = sorted(f for f in (os.listdir(OUT) if os.path.isdir(OUT) else []) if f.startswith('clip_') and f.endswith(('.png', '.png.import')) and not built(f))
    for f in orphans:
        if not check:
            os.remove(os.path.join(OUT, f))
            if os.path.exists(os.path.join(JL.RAW, f)): os.remove(os.path.join(JL.RAW, f))
            print('removed the orphan %s (no clip of the table builds it)' % f)
    for line in report:
        print(line)
    if check:
        if orphans:
            print('JOE CLIPS: orphan files nothing builds (%s) - run: python3 tools/pixellab/anim_assemble.py' % ', '.join(orphans))
            return 1
        if selftest() != 0:
            return 1
        if stale:
            print('JOE CLIPS: stale (%s) - run: python3 tools/pixellab/anim_assemble.py' % ', '.join(stale))
            return 1
        print('JOE CLIPS: assets/players/joe_v2/clip_* are what the saved Pixel Lab responses build, and every clip passes the on-model gate (%d files)' % len(files))
        return 0
    print('wrote %d files to %s' % (len(files), OUT))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
