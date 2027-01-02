#!/usr/bin/env python3
"""THE QUESTS' WORDS AS A WORKBOOK the owner writes in (docs/writing/quest_text.xlsx; owner 2026-12-28).

  python3 tools/quest_text.py --write [out.xlsx]     make it from the game's own files (refuses to write over a workbook that has the owner's writing in it)
  python3 tools/quest_text.py --apply in.xlsx [--dry]  put the yellow column into data/quests.json and data/survivor_dialogue.json, keeping their layout
  python3 tools/quest_text.py --check                 every step of every quest is described here, and a round trip changes what it should and nothing else

The structure (what a step is, how you get to it, who speaks) is described in STORY below: a new quest or state needs a row there. Text that lives in a script (`code|...`), the
notes and the new-writing sheet are not applied by the tool: --apply prints them, to be done by hand."""
import json, os, re, sys, tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FILES = {"quests": "data/quests.json", "chat": "data/survivor_dialogue.json"}
OUT = os.path.join(ROOT, "docs/writing/quest_text.xlsx")
EXTRA = 2                                       # empty rows under each set of spoken lines
MAX_BRIEF = 38                                  # quest_test refuses a longer one
AIM = {"Title": 28, "Spoken line": 90, "Journal": 220, "Choice": 40, "Message": 60, "Listening at the door": 90, "Pram": 45, "Name": 28, "Upgrade": 28, "End of run summary": 60}

# --- the structure ------------------------------------------------------------------------------
# quest -> its summary and its steps in story order: state, name, what is happening, how the player gets here, where it can go, who can speak ("" = nobody is there to), is the quest box shown
STORY = {
    "ethel": {"who": "Ethel", "what": "An old woman's husband has been bitten. Give her medicine, or end it for him.", "steps": [
        ("offer", "1. Ethel asks for help", "Ethel stands over her husband in their flat and begs for medicine.", "Run 1: walk into the flat and talk to her.", "First aid kit or bandages: 2a. End it: 2b. Leave: stays here. She dies: 3. Never came: by run 2 both have turned.", "Ethel", True),
        ("supplied", "2a. You gave her supplies", "She thanks you and stays with him. LATER RUNS: both have turned, and the kit lies there half used.", "You chose to give her something.", "Nowhere: this ending holds.", "Ethel", True),
        ("mercy", "2b. You ended it", "Her husband is dead. RUN 2: she is still beside him, grieving. RUN 3: both are dead, and a revolver lies by her.", "You chose to put him out of his misery.", "Nowhere: this ending holds.", "Ethel", True),
        ("lost", "3. Ethel is dead", "Something killed Ethel before you chose.", "She died after you had met her.", "Nowhere.", "", True)]},
    "baby": {"who": "The parent", "what": "A baby is crying in an empty flat. Carry them down to their parent, or leave them.", "steps": [
        ("offer", "1. The baby in the pram", "Crying is heard through the door. Inside is a pram and nobody else. The pram itself asks the question.", "Walk past or into the flat.", "Take them: 2a. Leave them: 2b.", "", True),
        ("carry", "2a. Carrying the baby", "The baby is on your front and your stamina is halved. The parent is 3 to 10 floors down.", "You took the baby (you can come back and do it after 2b or 3b).", "Reach the parent: 3a. Die carrying them: the parent finds them, 4a.", "", True),
        ("home", "3a. Back with their parent", "The parent takes the baby and patches you up.", "You reached the parent with the baby.", "Next run: 4a.", "The parent", True),
        ("safe", "4a. Later runs: the safe floor", "The parent walks their own floor with a gun and the baby. No enemies, every door open, supplies by the pram.", "A run has passed since 2a or 3a.", "Nowhere: this ending holds.", "The parent", False),
        ("left", "2b. You left the baby", "The baby is still in the pram and can still be fetched.", "You said no, or walked away and went down.", "Go back for them: 2a. Meet the parent: 3b. Next run: 4b.", "", False),
        ("told", "3b. The parent on their way up", "The parent stops you on a lower floor and asks about their baby.", "You met the parent without the baby.", "Go back for the baby: 2a. Next run: 4b.", "The parent", True),
        ("gone", "4b. Later runs: the parent attacks", "The parent is in the flat, out of their mind. No baby. They attack without a word and never leave the flat.", "A run has passed since 2b or 3b.", "Kill them: 5b. Run: stays here.", "", False),
        ("over", "5b. The parent is dead", "They leave a legendary bat.", "You killed them.", "Nowhere.", "", False)]},
    "lift": {"who": "The maintenance worker", "what": "He can run the lift ten floors down, if you bring three fuses and stay close.", "steps": [
        ("offer", "1. He needs fuses", "He works at an open fuse box by the lift. He calls out as you come near. Fuses can be handed over a few at a time.", "Reach his floor and talk to him.", "Third fuse: 2. Go more than three floors away: 5.", "The maintenance worker", True),
        ("done", "2. The lift is running", "One ride, ten floors down. He talks to you over the car's speaker.", "You gave him the last fuse.", "Take the ride: 3.", "The maintenance worker", True),
        ("rode", "3. You took the ride", "The ride is used. You would only see him again by climbing back up.", "You rode the lift.", "Next run: 4.", "The maintenance worker", False),
        ("again", "4. Later runs: one more fuse", "Two of the fuses held. One more and it goes again, for this character.", "A run has passed since the ride.", "One fuse: 2.", "The maintenance worker", False),
        ("lost", "5. You went too far", "He is dead by his fuse box with three of the things over him. The box now takes your own fuses.", "You went more than three floors from him before he was paid.", "Nowhere.", "", True)]},
    "breach": {"who": "The neighbour", "what": "Screams from a flat with its door broken in. Reach the neighbour before the things do.", "steps": [
        ("screams", "1. Somebody is screaming", "The things are walking slowly to the far end of the flat, where a neighbour is cornered.", "Come to the floor: the screams begin.", "Kill them in time: 2. Too slow, or leave until next run: 4.", "", True),
        ("saved", "2. You got to them", "They are alive, and can teach you something. The biggest of the things drops the flat's key.", "Every one of the things in there is dead.", "Ask how they could tell: 3. Let them rest: stays here.", "The neighbour", True),
        ("taught", "3. They teach you to listen", "You get the upgrade. This line is said once, straight after your choice; from then on they talk as an ordinary neighbour you saved.", "You asked.", "Nowhere: this ending holds.", "The neighbour", True),
        ("lost", "4. You were too late", "They are dead at the far end of the flat.", "The things reached them, or a run passed.", "Nowhere.", "", True)]},
    "walk": {"who": "The neighbour", "what": "A neighbour is caught on the wrong floor. Walk them down to their own flat, four to six floors below.", "steps": [
        ("offer", "1. They ask to come with you", "They are standing in a corridor and call to you. They have nothing to fight with.", "Reach their floor and talk to them.", "Come with me: 2. Not now: stays here.", "The neighbour", True),
        ("walking", "2. Walking with you", "They keep a step behind, come through doors, stairs and the lift after you, and get behind you when a thing is near.", "You said yes, or told them to come on.", "Wait here: 3. Their flat: 4. A thing on them for too long: 6.", "The neighbour", False),
        ("waiting", "3. Waiting for you", "They keep low where you left them. They also end up here if you leave a floor while a thing is on them, or if you die.", "You told them to wait, left them behind, or a run ended.", "Come on: 2.", "The neighbour", False),
        ("home", "4. Home", "On their own floor they walk to their door. They see to your wounds and offer to teach you one of two things.", "You got them to their floor.", "Either lesson: 5.", "The neighbour", True),
        ("settled", "5. Safe in their flat", "LATER RUNS: their flat is safe, they patch you up once a run and have put a little by for you.", "You chose a lesson.", "Nowhere: this ending holds.", "The neighbour", True),
        ("lost", "6. They didn't make it", "They lie where they fell, in this run and the later ones.", "A thing was on them for too long.", "Nowhere.", "", True)]},
    "johnny": {"who": "Johnny", "what": "Johnny trades: ten bullets for a very good gun, then twenty more for a lesson.", "steps": [
        ("offer", "1. Ten bullets for a gun", "Johnny holds his floor and keeps count of what you hand over, across all three characters.", "Reach his floor and talk to him.", "Tenth bullet: 2. Not now: stays here.", "Johnny", True),
        ("paid", "2. Twenty more", "He has given you the gun and offers to teach you something for twenty more.", "You have paid ten.", "Twentieth bullet: 3.", "Johnny", True),
        ("pick", "3. Choose what he teaches", "You pick one of two lessons.", "You have paid twenty more.", "Either lesson: 4.", "Johnny", True),
        ("done", "4. All square", "Nothing more to trade.", "You picked a lesson.", "Nowhere: this ending holds.", "Johnny", True),
        ("lost", "5. Johnny is dead", "In the game as it is, nothing can kill him, so this is not seen at present.", "Johnny died.", "Nowhere.", "", True)]},
}
# words that live in scripts, not in the data: (quest or "", where, type, when, text)
CODE = [
    ("", "scripts/quests.gd", "Quest box heading", "Above the quest's title when it begins", "NEW QUEST"),
    ("", "scripts/quests.gd", "Quest box heading", "When a quest moves on a step", "OBJECTIVE UPDATED"),
    ("", "scripts/quests.gd", "Quest box heading", "When a quest is finished", "QUEST COMPLETE"),
    ("", "scripts/quests.gd", "Quest box heading", "When a quest is lost", "QUEST FAILED"),
    ("", "scripts/quests.gd", "Message", "You have no space for what you would be given", "No room to carry it."),
    ("", "scripts/quests.gd", "Message", "The last payment would earn something you have no space for", "No room to carry it — make space and come back."),
    ("johnny", "scripts/quests.gd", "Upgrade", "Johnny's first lesson: its name", "Waste Not"),
    ("johnny", "scripts/quests.gd", "Message", "... and what it does", "A shot has a 20% chance not to use up a round."),
    ("johnny", "scripts/quests.gd", "Upgrade", "Johnny's second lesson: its name", "Johnny's Eye"),
    ("johnny", "scripts/quests.gd", "Message", "... and what it does", "+10% chance to land a headshot."),
    ("breach", "scripts/quests.gd", "Upgrade", "What the neighbour teaches you: its name", "Improved Hearing"),
    ("breach", "scripts/quests.gd", "Message", "... and what it does", "Listen 40% faster, and hear exactly how many are in there."),
    ("walk", "scripts/quests.gd", "Upgrade", "The first thing they can teach you: its name", "Soft Tread"),
    ("walk", "scripts/quests.gd", "Message", "... and what it does", "Your movement makes 25% less noise."),
    ("walk", "scripts/quests.gd", "Upgrade", "The second thing: its name", "Even Pace"),
    ("walk", "scripts/quests.gd", "Message", "... and what it does", "Sprinting uses 20% less stamina."),
    ("walk", "scripts/quest_walk.gd", "Message", "You leave a floor while a thing is on them", "One of the things was on them. You've left them behind."),
    ("walk", "scripts/quest_walk.gd", "Message", "The same, by going into a flat", "One of the things was on them. They're still out there."),
    ("walk", "scripts/quest_walk.gd", "Message", "You jump past a barricade they cannot get by", "They can't get past the barricade. You've left them behind."),
    ("walk", "scripts/quest_walk.gd", "Message", "You try to take them up to floor 29", "They won't go any further that way."),
    ("walk", "scripts/quest_walk.gd", "Message", "The lift goes past their floor (their flat's number follows)", "They got home. Flat %s."),
    ("walk", "scripts/quest_walk.gd", "Message", "A thing was on them for too long", "They didn't make it."),
    ("walk", "scripts/quest_walk.gd", "End of run summary", "If you got them home", "Walked a neighbour home."),
    ("baby", "scripts/quest_baby.gd", "Message", "When you hand the baby over", "They patch you up."),
    ("baby", "scripts/quest_baby.gd", "End of run summary", "If you killed the parent", "Killed somebody who was looking for their child."),
]
TO_COME = [
    ("002", "The Shopkeeper", "The things are attacking the lift doors on floor 25. Save the shopkeeper, and the shop is there for every run; sneak past, and later runs find him dead with a few things to take, and no shop or upgrades at all."),
    ("005", "The Prepper", "A strangely locked door and somebody moving behind it. She was ready for the end of the world, the wrong one, and she does not rule out that the government did this too. Bring her what she needs and you can heal and resupply; leave her, and later runs find her harder to please. A joke at her own expense."),
    ("008", "Key to the Lost Heirloom", "Not designed yet."),
    ("009", "The Looter", "Not designed yet."),
    ("011", "The Stolen Sword", "Not designed yet."),
]
MOMENTS = {
    "all": ("Anybody", {"fire": "Fire near them", "hurt": "They are hit", "death": "They die", "rescue_call": "Cornered, shouting for help", "rescue_saved": "You have just saved them", "rescue_overrun": "You were too late",
        "rescue_thanks": "Talking to them after you saved them", "haven_tend": "A later run: they see to your wounds", "haven_fine": "A later run: you are not hurt", "haven_again": "A later run: they have already helped you", "failing": "Losing a fight",
        "word_owed": "They owe you a favour", "word_ask": "You ask if they have seen something", "word_spot": "They send you to a good flat", "word_seen": "They know where the thing you asked for is", "word_nowhere": "They have nowhere to send you",
        "tip_fire": "Advice: a fire", "tip_blocked": "Advice: blocked stairs", "tip_growth": "Advice: plants in the way", "tip_big": "Advice: a big one", "tip_workshop": "Advice: a maintenance room", "tip_trader": "Advice: the shopkeeper"}),
    "defender": ("Somebody who fights (Johnny, the worker and the parent use these too)", {"greet": "You come near for the first time", "greet_again": "You come near again", "spot": "They see one coming", "engage": "They fight", "help": "They help you fight", "wounded": "Badly hurt", "recovered": "Able to fight again",
        "out_of_ammo": "Gun is empty", "clear": "The fight is over", "thanks": "You helped them", "helped": "You stood by them: their floor will be quiet later", "helped_last": "The same, in the last run", "haven": "Holding a quiet floor (also the parent on the safe floor)"}),
    "hider": ("Somebody hiding (the neighbour in Into the Breach too)", {"peek": "They hear you", "trust": "They see you are a person", "freeze": "Keeping still", "panic": "Found", "relieved": "The danger has gone", "gift": "They give you something", "thanks": "Talking afterwards", "cornered": "Nowhere to run"}),
    "patient": ("Ethel's husband, in bed", {"ache": "Lying there hurt", "thanks": "After you have helped him"}),
    "walker": ("The neighbour who walks with you", {"greet": "You come near for the first time", "greet_again": "You come near again", "nearly": "On their own floor, making for their door"}),
    "waiter": ("Somebody waiting at the lift", {"mutter": "Talking to themselves", "bang": "Banging on the doors", "startle": "You surprise them", "calm": "You calm them down", "thanks": "Talking afterwards", "flee": "They run"}),
}

# --- json, with where each value sits in the file ------------------------------------------------

def spans(text):
    """path tuple -> (start, end) of every value in the file."""
    out, ws, dec = {}, re.compile(r"\s*"), json.JSONDecoder()
    def skip(i): return ws.match(text, i).end()
    def value(i, path):
        i = skip(i); start = i
        if text[i] == "{":
            i = skip(i + 1)
            while text[i] != "}":
                k, i = dec.raw_decode(text, i); i = skip(i); i = skip(value(i + 1, path + (k,)))
                if text[i] == ",": i = skip(i + 1)
            i += 1
        elif text[i] == "[":
            i, n = skip(i + 1), 0
            while text[i] != "]":
                i = skip(value(i, path + (str(n),))); n += 1
                if text[i] == ",": i = skip(i + 1)
            i += 1
        else:
            _, i = dec.raw_decode(text, i)
        out[path] = (start, i)
        return i
    value(0, ())
    return out


def at(data, path):
    for k in path:
        data = data[int(k)] if isinstance(data, list) else data[k]
    return data


def load(name):
    return open(os.path.join(ROOT, FILES[name]), encoding="utf-8").read()


# --- the rows ------------------------------------------------------------------------------------

def quest_rows(q, d):
    """[(section heading or None, [row...])]; a row = dict(id, kind, who, when, text, note)."""
    s, rows = STORY[q], []
    def row(path, kind, who, when, note=""):
        rows.append(dict(id="|".join(("quests", q) + path), kind=kind, who=who, when=when, text=at(d, path), note=note))
    def pool(path, kind, who, when, note=""):
        have = at(d, path)
        for i in range(len(have)):
            row(path + (str(i),), kind, who, when, note if i == 0 else "")
        for i in range(EXTRA):
            rows.append(dict(id="|".join(("quests", q) + path + ("+%d" % i,)), kind=kind, who=who, when=when, text="", note="Room for another line" if i == 0 else ""))
    out = []
    row(("title",), "Title", "", "On the quest box and in the journal")
    for path, name in [(("npc",), d.get("npc"))] + [(("npcs", k), v) for k, v in d.get("npcs", {}).items()]:
        if name: row(path + ("name",), "Name", "", "Where the game has to name them")
    for k, when in [("listen", "Listening at the flat's door"), ("listen_after", "Listening there once they are safe"), ("listen_gone", "Listening in a later run, if you left the baby")]:
        if k in d: row((k,), "Listening at the door", "Narration", when)
    if "hail" in d: row(("hail",), "Spoken line", s["who"], "Called across the corridor, before you have met")
    if "leash_warning" in d: row(("leash_warning",), "Message", "Narration", "You are exactly three floors from him")
    out.append(("Whole quest", rows)); rows = []
    for st, name, _what, _how, _next, who, boxed in s["steps"]:
        sd = d["states"][st]
        if st == s["steps"][0][0] and "pram" in d:
            row(("pram", "prompt"), "Pram", "Prompt", "Standing by the pram")
            row(("pram", "line"), "Pram", "Narration", "Looking into the pram")
            row(("pram", "choices", "0"), "Choice", "You", "First answer: take the baby"); row(("pram", "choices", "1"), "Choice", "You", "Second answer: leave them")
        row(("states", st, "brief"), "Quest box", "", "The one short line on the quest box" if boxed else "Not on screen at present", "%d letters at the very most" % MAX_BRIEF)
        row(("states", st, "journal"), "Journal", "", "The quest's entry in the journal")
        if who:
            pool(("states", st, "lines"), "Spoken line", who, "Talking to %s (one is picked at random)" % ("them" if who.startswith("The ") else who))
        for i, c in enumerate(sd["choices"]):
            p = ("states", st, "choices", str(i))
            row(p + ("label",), "Choice", "You", "Answer %d" % (i + 1))
            if "more" in c.get("pay", {}): row(p + ("pay", "more"), "Spoken line", who, "After you hand over some, but not all")
            if "collect" in c.get("pay", {}): row(p + ("pay", "collect"), "Choice", "You", "Replaces that answer if it is paid and only needs collecting (rare)")
            for j, e in enumerate(c.get("do", [])):
                if e.startswith("banner:"):
                    row(p + ("do", str(j)), "Message", "Narration", "After you choose \"%s\"" % re.sub(r" \(\{paid.*", "", c["label"])); rows[-1]["text"] = e[7:]
        if q == "ethel" and st == "mercy":
            pool(("talk_mourn", "2"), "Spoken line", "Ethel", "Run 2: talking to her while she grieves")
        if q == "lift" and st == "done":
            row(("speaker", "going"), "Spoken line", who, "Over the speaker, as the lift sets off"); row(("speaker", "there"), "Spoken line", who, "Over the speaker, as it arrives")
        out.append((name, rows)); rows = []
    code = [dict(id="code|%s|%s" % (f, t), kind=k, who="", when=w, text=t, note="Kept in the code: Claude changes this one by hand") for cq, f, k, w, t in CODE if cq == q]
    if code: out.append(("Other words", code))
    return out


def chat_rows(d):
    out = []
    for g, (label, moments) in MOMENTS.items():
        rows = []
        for m, when in moments.items():
            for i, t in enumerate(d[g][m]):
                rows.append(dict(id="chat|%s|%s|%d" % (g, m, i), kind="Spoken line", who="", when=when, text=t, note=""))
            rows.append(dict(id="chat|%s|%s|+0" % (g, m), kind="Spoken line", who="", when=when, text="", note="Room for another line"))
        out.append((label, rows))
    return out


# --- the workbook --------------------------------------------------------------------------------
HEAD = ["When the player sees it", "What it is", "Who says it", "In the game now", "YOUR TEXT", "Letters", "Aim for", "Fits?", "Notes", "Reference (leave alone)"]
WIDE = [36, 18, 20, 52, 52, 9, 9, 14, 34, 40]


def write(path):
    from openpyxl import Workbook
    from openpyxl.styles import Alignment, Border, Font, PatternFill, Side
    from openpyxl.formatting.rule import FormulaRule
    quests = json.loads(load("quests")); chat = json.loads(load("chat"))
    F = lambda **k: Font(name="Arial", size=k.pop("size", 10), **k)
    fill = lambda c: PatternFill("solid", fgColor=c)
    line = Side(style="thin", color="D0D0D0"); box = Border(top=line, bottom=line, left=line, right=line)
    wrap = Alignment(wrap_text=True, vertical="top"); YELLOW, DARK, BAND, GREY = "FFF6CC", "2B2F36", "DCE3EA", "F3F3F3"
    wb = Workbook()

    def tall(ws, r, cells):
        need = 1
        for text, w in cells:
            need = max(need, sum(max(1, -(-len(p) // max(int(w * 0.95), 1))) for p in str(text or "").split("\n")))
        ws.row_dimensions[r].height = 14.0 * need + 4

    def header(ws, r, names, widths):
        for i, (n, w) in enumerate(zip(names, widths), 1):
            c = ws.cell(r, i, n); c.font = F(bold=True, color="FFFFFF"); c.fill = fill(DARK); c.alignment = Alignment(wrap_text=True, vertical="center")
            ws.column_dimensions[c.column_letter].width = w
        ws.row_dimensions[r].height = 22

    def title(ws, text, under):
        ws["A1"] = text; ws["A1"].font = F(size=16, bold=True); ws["A2"] = under; ws["A2"].font = F(color="555555"); ws.row_dimensions[1].height = 26
        ws.sheet_view.showGridLines = False
        ws.page_setup.orientation = "landscape"; ws.page_setup.fitToWidth = 1; ws.page_setup.fitToHeight = 0; ws.sheet_properties.pageSetUpPr.fitToPage = True

    def put(ws, r, values, yellow=(), grey=()):
        for i, v in enumerate(values, 1):
            c = ws.cell(r, i, v); c.font = F(color="8A8A8A", size=8) if i in grey else F(); c.alignment = wrap; c.border = box
            if i in yellow: c.fill = fill(YELLOW)

    def text_sheet(ws, name, under, sections):
        title(ws, name, under); header(ws, 4, HEAD, WIDE); ws.freeze_panes = "E5"; r = 5
        for heading, rows in sections:
            for i in range(1, 11): ws.cell(r, i).fill = fill(BAND)
            ws.cell(r, 1, heading).font = F(bold=True, size=11); ws.row_dimensions[r].height = 20; r += 1
            for w in rows:
                aim = MAX_BRIEF if w["kind"] == "Quest box" else AIM.get(w["kind"], 40)
                put(ws, r, [w["when"], w["kind"], w["who"], w["text"], None, '=LEN(IF(E%d<>"",E%d,D%d))' % (r, r, r), aim, '=IF(F%d=0,"",IF(F%d<=G%d,"OK",(F%d-G%d)&" over"))' % (r, r, r, r, r), w["note"], w["id"]], yellow=(5,), grey=(10,))
                for col in (4, 5): ws.cell(r, col).number_format = "@"
                tall(ws, r, [(w["when"], WIDE[0]), (w["text"], WIDE[3]), (w["note"], WIDE[8])]); r += 1
        ws.conditional_formatting.add("H5:H%d" % (r - 1), FormulaRule(formula=['ISNUMBER(SEARCH("over",H5))'], font=Font(color="C00000", bold=True)))
        ws.print_title_rows = "4:4"
        return r - 1

    # quests, in number order
    order = sorted(STORY, key=lambda q: quests[q]["number"]); sheets = {}
    start, smap = wb.active, wb.create_sheet("Story map")
    start.title = "Start here"
    for q in order:
        n = "%s %s" % (quests[q]["number"], quests[q]["title"]); ws = wb.create_sheet(n)
        sheets[q] = (n, text_sheet(ws, n, STORY[q]["what"] + "  Write in the yellow column. The steps are explained on the Story map.", quest_rows(q, quests[q])))
    shared = wb.create_sheet("Shared words")
    sheets["shared"] = ("Shared words", text_sheet(shared, "Shared words", "Used by every quest.", [("On screen", [dict(id="code|%s|%s" % (f, t), kind=k, who="", when=w, text=t, note="Kept in the code: Claude changes this one by hand") for cq, f, k, w, t in CODE if cq == ""])]))
    ch = wb.create_sheet("Everyday lines")
    sheets["chat"] = ("Everyday lines", text_sheet(ch, "Everyday lines", "What people in the building say outside a quest. Quest people use these too, when they greet you, fight or are hurt.", chat_rows(chat)))

    title(smap, "Story map", "Every quest step by step: what happens, how you get there and where it can go. Add your own ideas in the yellow column.")
    header(smap, 4, ["Quest", "Step", "What happens", "How you get here", "Where it can go", "Who can speak", "YOUR STORY NOTES"], [24, 32, 50, 36, 46, 22, 52]); smap.freeze_panes = "C5"; r = 5
    for q in order:
        for i in range(1, 8): smap.cell(r, i).fill = fill(BAND)
        smap.cell(r, 1, "%s. %s" % (sheets[q][0], STORY[q]["what"])).font = F(bold=True, size=11)
        smap.cell(r, 7).fill = fill(YELLOW); smap.row_dimensions[r].height = 20; r += 1
        for _st, name, what, how, nxt, who, _b in STORY[q]["steps"]:
            put(smap, r, [quests[q]["title"], name, what, how, nxt, who or "Nobody", None], yellow=(7,)); tall(smap, r, [(what, 50), (how, 36), (nxt, 46)]); r += 1

    new = wb.create_sheet("New writing")
    title(new, "New writing", "For anything that has no place yet: extra scenes, a new step, a whole quest. Claude reads this and builds or asks.")
    header(new, 4, ["Quest", "Step or scene", "Who says it", "Text", "Notes: when, why, what it should feel like"], [28, 30, 24, 64, 60]); new.freeze_panes = "A5"
    put(new, 5, ["EXAMPLE: The Babysitter", "3a. Back with their parent", "The parent", "You've got my little one. I heard them all the way up the stairs.", "If the player took more than one run to get here. Out of breath, half laughing."])
    for i in range(1, 6): new.cell(5, i).font = F(italic=True, color="777777"); new.cell(5, i).fill = fill(GREY)
    new.row_dimensions[5].height = 32
    for r in range(6, 56): put(new, r, [None] * 5, yellow=range(1, 6)); new.row_dimensions[r].height = 32

    come = wb.create_sheet("Quests to come")
    title(come, "Quests to come", "Not built yet. The outline is from your quest list; the yellow columns are yours.")
    header(come, 4, ["Number", "Quest", "The outline so far", "YOUR STORY", "WHO IS IN IT", "HOW IT CAN END"], [10, 28, 60, 60, 36, 48]); come.freeze_panes = "C5"
    for r, (n, t, o) in enumerate(TO_COME, 5): put(come, r, [n, t, o, None, None, None], yellow=(4, 5, 6)); tall(come, r, [(o, 60)]); come.row_dimensions[r].height = max(come.row_dimensions[r].height, 60)

    title(start, "Descend From 30: quest text", "Every word the five built quests say, and room for yours.")
    for col, w in zip("ABCDE", [30, 62, 16, 18, 18]): start.column_dimensions[col].width = w
    how = [("Write in the yellow cells", "The white column beside each one is what the game says now. Leave yellow empty to keep it."),
           ("To remove a line", "Type DELETE in the yellow cell. Works for spoken lines that have others beside them."),
           ("To add a line", "Use the empty rows under a set of lines. The game picks one of the set at random each time."),
           ("Words in { }", "The game fills these in: {flat} 2304, {floor} 23, {goal} how many are asked for, {paid} how many you have given, {left} how many are still owed, {to} the floor somebody lives on, {at} the floor they are waiting on. In Everyday lines, {item}, {where} and {player} too. Keep the brackets exactly as they are. A line can only use the ones its own row uses, plus {flat} and {floor} on the quest sheets."),
           ("Aim for", "A comfortable length on screen. Going a little over is fine, except the Quest box line, which cannot be longer than %d." % MAX_BRIEF),
           ("House rules", "British English. Nobody names what is happening or what caused it, nobody was prepared, and the enemies are only ever \"the things\"."),
           ("When you are ready", "Save the file and send it to Claude. It is put into the game from the yellow cells, so the last column has to stay as it is.")]
    r = 4
    for a, b in how:
        put(start, r, [a, b]); start.cell(r, 1).font = F(bold=True); start.merge_cells(start_row=r, start_column=2, end_row=r, end_column=5); tall(start, r, [(b, 112)]); r += 1
    start.cell(4, 1).fill = fill(YELLOW)
    r += 1; put(start, r, ["EXAMPLE: Talking to Johnny", "In the game now: We're square. Don't go getting yourself killed.", "You write:", "All square, mate. Mind yourself."]); start.merge_cells(start_row=r, start_column=4, end_row=r, end_column=5)
    for i in range(1, 6): start.cell(r, i).font = F(italic=True, color="777777"); start.cell(r, i).fill = fill(GREY)
    start.row_dimensions[r].height = 18; r += 2
    for i, h in enumerate(["Sheet", "What is on it", "In the game now", "Yours so far"], 1):
        c = start.cell(r, i, h); c.font = F(bold=True, color="FFFFFF"); c.fill = fill(DARK)
    r += 1; first = r
    for q in order + ["shared", "chat"]:
        n, last = sheets[q]; ref = "'%s'!" % n.replace("'", "''")
        put(start, r, [n, STORY[q]["what"] if q in STORY else {"shared": "Headings and messages every quest uses.", "chat": "Greetings, fights, thanks: everybody in the building."}[q],
            "=COUNTA(%s$D$5:$D$%d)" % (ref, last), "=COUNTA(%s$E$5:$E$%d)" % (ref, last)]); start.cell(r, 1).hyperlink = "#%sA1" % ref; start.cell(r, 1).font = F(color="0563C1", underline="single")
        tall(start, r, [(start.cell(r, 2).value, 62)]); r += 1
    put(start, r, ["Total", "", "=SUM(C%d:C%d)" % (first, r - 1), "=SUM(D%d:D%d)" % (first, r - 1)])
    for i in range(1, 5): start.cell(r, i).font = F(bold=True)
    for n, what in [("Story map", "The shape of every quest, step by step. Read this first."), ("New writing", "Anything that has no place yet."), ("Quests to come", "The six that are not built.")]:
        r += 1; put(start, r, [n, what]); start.cell(r, 1).hyperlink = "#'%s'!A1" % n; start.cell(r, 1).font = F(color="0563C1", underline="single")
    wb.save(path)


# --- back into the game --------------------------------------------------------------------------

def read(path):
    """([(id, current, theirs)], [things for a person to read])"""
    from openpyxl import load_workbook
    wb = load_workbook(path); edits, notes = [], []
    for ws in wb.worksheets:
        heads = [c.value for c in ws[4]]
        if heads[:10] == HEAD:
            for r in ws.iter_rows(min_row=5, values_only=True):
                if len(r) > 9 and r[9] and r[4] not in (None, "") and str(r[4]).strip():
                    edits.append((str(r[9]), r[3] or "", str(r[4]).strip()))
        elif ws.title in ("Story map", "New writing", "Quests to come"):
            for r in ws.iter_rows(min_row=5, values_only=True):
                mine = [v for i, v in enumerate(r) if v and ("YOUR" in str(heads[i]) or "WHO IS" in str(heads[i]) or "HOW IT CAN" in str(heads[i]) or ws.title == "New writing")]
                if mine and not str(r[0]).startswith("EXAMPLE"): notes.append("%s | %s" % (ws.title, " | ".join(str(v) for v in r if v)))
    return edits, notes


def merge(texts, edits):
    """The files with the edits in. Returns ({name: text}, applied, problems, by hand)."""
    done, bad, hand = 0, [], []
    out = dict(texts)
    for name in FILES:
        data, where, swaps, pools = json.loads(texts[name]), spans(texts[name]), [], {}
        for id_, cur, new in edits:
            p = id_.split("|")
            if p[0] == "code":
                if name == "quests": hand.append("%s: \"%s\" -> \"%s\"" % (p[1], cur, new))
                continue
            if p[0] != name: continue
            path = tuple(p[1:]); adding = path[-1].startswith("+")
            try:
                old = "" if adding else at(data, path); at(data, path[:-1])
            except (KeyError, IndexError, ValueError, TypeError):
                bad.append("%s: no such place in the game now" % id_); continue
            pre = "banner:" if len(path) > 1 and path[-2] == "do" else ""
            if old != pre + cur if not adding else False:
                bad.append("%s: the game's text has changed since the workbook was made (\"%s\")" % (id_, old)); continue
            in_pool = (path[-2:-1] == ("lines",)) or "talk_mourn" in path or name == "chat"
            if new == "DELETE" and not in_pool:
                bad.append("%s: this one cannot be removed" % id_); continue
            siblings = " ".join(at(data, path[:-1])) if in_pool else str(old)
            allowed = set(re.findall(r"\{\w+\}", siblings)) | ({"{flat}", "{floor}"} | ({"{to}", "{at}"} if path[0] == "walk" else set()) if name == "quests" else {"{player}"})
            odd = set(re.findall(r"\{[^}]*\}?|\}", new)) - allowed
            if odd: bad.append("%s: the game cannot fill in %s here" % (id_, " ".join(sorted(odd)))); continue
            if path[-1] == "brief" and len(new) > MAX_BRIEF: bad.append("%s: %d letters, %d at most" % (id_, len(new), MAX_BRIEF)); continue
            if in_pool: pools.setdefault(path[:-1], []).append((path[-1], new))
            else: swaps.append((where[path], json.dumps(pre + new, ensure_ascii=False)))
            done += 1
        for path, ch in pools.items():
            have = list(at(data, path))
            for k, new in ch:
                if not k.startswith("+"): have[int(k)] = None if new == "DELETE" else new
            have = [h for h in have if h is not None] + [n for k, n in ch if k.startswith("+") and n != "DELETE"]
            if not have and at(data, path): bad.append("%s: that would leave nobody anything to say" % "|".join(path)); done -= len(ch); continue
            swaps.append((where[path], "[" + ", ".join(json.dumps(h, ensure_ascii=False) for h in have) + "]"))
        t = texts[name]
        for (a, b), s in sorted(swaps, reverse=True): t = t[:a] + s + t[b:]
        json.loads(t); out[name] = t
    return out, done, bad, hand


def check():
    bad, quests, chat = [], json.loads(load("quests")), json.loads(load("chat"))
    built = [q for q in quests if not q.startswith("_")]
    if set(built) != set(STORY): bad.append("STORY has %s, the game has %s" % (sorted(STORY), sorted(built)))
    for q in built:
        if {s[0] for s in STORY[q]["steps"]} != set(quests[q]["states"]): bad.append("%s: steps differ from its states" % q)
    for g, (_l, m) in MOMENTS.items():
        if set(m) != set(chat[g]): bad.append("everyday lines, %s: %s" % (g, set(m) ^ set(chat[g])))
    if set(MOMENTS) != {k for k in chat if not k.startswith("_")}: bad.append("everyday lines: groups differ")
    for _q, f, _k, _w, t in CODE:
        if '"%s"' % t not in open(os.path.join(ROOT, f), encoding="utf-8").read(): bad.append("%s no longer says \"%s\"" % (f, t))
    if bad: return bad
    # every string a player can read is in some row
    ids = {r["id"] for q in built for _h, rows in quest_rows(q, quests[q]) for r in rows}
    PLAIN = {"number", "kind", "start", "on_giver_died", "giver", "role", "weapon", "item", "ledger", "noun", "key", "drop", "gun", "body", "mood"}
    for q in built:
        for p in spans(load("quests")):
            if p[:1] != (q,) or not isinstance(at(quests, p), str) or PLAIN & set(p) or ("world" in p): continue
            if "do" in p and not at(quests, p).startswith("banner:"): continue
            if "lines" in p and not next(s for s in STORY[q]["steps"] if s[0] == p[2])[5]: bad.append("%s: a line nobody is there to say" % "|".join(p)); continue
            if "|".join(("quests",) + p) not in ids: bad.append("%s is not in the workbook" % "|".join(p))
    # there and back
    from openpyxl import load_workbook
    with tempfile.TemporaryDirectory() as tmp:
        f = os.path.join(tmp, "t.xlsx"); write(f)
        texts = {n: load(n) for n in FILES}
        same, n, b, _h = merge(texts, read(f)[0])
        if n or b or same != texts: bad.append("an untouched workbook changes something")
        wb = load_workbook(f); want, count = {}, 0
        for ws in wb.worksheets:
            if [c.value for c in ws[4]][:10] != HEAD: continue
            for r in range(5, ws.max_row + 1):
                i = ws.cell(r, 10).value
                if i and not i.startswith("code"):
                    ws.cell(r, 5).value = v = "Test \"%d\" é " % r + " ".join(re.findall(r"\{\w+\}", ws.cell(r, 4).value or "")); want[i] = v.strip(); count += 1
        wb["New writing"]["D6"] = "a scene"; wb.save(f)
        edits, notes = read(f); new, n, b, _h = merge(texts, edits)
        long = [x for x in b if "at most" in x]
        if len(b) != len(long) or n + len(long) != count: bad.append("filling every yellow cell: %d of %d went in, %s" % (n, count, b[:3]))
        if len(notes) != 1: bad.append("a note in New writing was not read (%s)" % notes)
        for i, v in want.items():
            p = i.split("|")
            if p[-1].startswith("+"): ok = v in at(json.loads(new[p[0]]), p[1:-1])
            else: ok = str(at(json.loads(new[p[0]]), p[1:])).removeprefix("banner:") == v or any(i in x for x in long)
            if not ok: bad.append("%s did not arrive" % i)
        for e, word in [(("quests|baby|states|carry|brief", quests["baby"]["states"]["carry"]["brief"], "x" * 39), "at most"), (("quests|baby|title", "something else", "x"), "changed"),
                        (("quests|baby|title", quests["baby"]["title"], "{flot}"), "fill in"), (("quests|baby|title", quests["baby"]["title"], "DELETE"), "removed"), (("quests|johnny|states|done|lines|0", quests["johnny"]["states"]["done"]["lines"][0], "DELETE"), "nobody")]:
            t, n, b, _h = merge(texts, [e])
            if n or t != texts or not b or word not in b[0]: bad.append("this should be refused: %s" % (e,))
    return bad


if __name__ == "__main__":
    a = sys.argv[1:]
    if a[:1] == ["--check"]:
        b = check(); print("\n".join(b) if b else "QUEST TEXT: OK (every step, line and round trip)"); sys.exit(1 if b else 0)
    if a[:1] == ["--write"]:
        out = a[1] if len(a) > 1 else OUT
        if os.path.exists(out) and any(read(out)): sys.exit("%s has writing in it: --apply it first, or give another name" % out)
        write(out); print(out)
    elif a[:1] == ["--apply"] and len(a) > 1:
        edits, notes = read(a[1]); new, n, b, hand = merge({k: load(k) for k in FILES}, edits)
        if "--dry" not in a:
            for k in FILES: open(os.path.join(ROOT, FILES[k]), "w", encoding="utf-8").write(new[k])
        print("%d put in%s" % (n, " (dry run: nothing written)" if "--dry" in a else ""))
        for t, l in [("NOT PUT IN", b), ("BY HAND, IN THE CODE", hand), ("TO READ", notes)]:
            if l: print("\n%s\n  %s" % (t, "\n  ".join(l)))
    else:
        sys.exit(__doc__)
