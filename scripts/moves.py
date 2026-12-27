"""Turns the recorded movement of the models (anim-*.json, outside this repo) into src/client/moves/*.luau.
Run it with any Python 3, for example Blender's: python scripts/moves.py [name ...]"""
import json, sys
from pathlib import Path

ASSETS = Path("C:/Users/easce/Projects/Roblox/Assets/GoingDown")
OUT = Path(__file__).resolve().parent.parent / "src/client/moves"


def load(path):
    return json.loads((ASSETS / path).read_text(encoding="utf8"))


def track(rows):
    """Ten-thousandths in one line of text; src/shared/Moves.luau reads it back."""
    flat = [v for row in rows for v in (row if isinstance(row, list) else [row])]
    return '"' + " ".join(str(round(v * 10000)) for v in flat) + '"'


def lua(value, depth=0):
    """A dict becomes a table; strings that are already quoted, numbers and lists of numbers stay as they are."""
    if isinstance(value, dict):
        pad = "\t" * (depth + 1)
        body = "".join(f"{pad}{k} = {lua(v, depth + 1)},\n" for k, v in value.items())
        return "{\n" + body + "\t" * depth + "}"
    if isinstance(value, (list, tuple)):
        return "{ " + ", ".join(lua(v) for v in value) + " }"
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, float):
        return f"{value:.5g}"
    return str(value)


def tracks(table):
    return {name: track(rows) for name, rows in table.items()}


def machine_shake():
    weak, strong = load("vending-machine/anim-shake-weak.json"), load("vending-machine/anim-shake-strong.json")
    return "The vending machine's shake, weakest and strongest.", """{
	fps: number,
	kick: number,
	origins: { [string]: { number } },
	weak: { [string]: string },
	strong: { [string]: string },
	weakLight: { [string]: string },
	strongLight: { [string]: string },
}""", {
        "fps": weak["fps"],
        "kick": weak["marks"]["kick"],
        "origins": weak["origins"],
        "weak": tracks(weak["tracks"]),
        "strong": tracks(strong["tracks"]),
        "weakLight": tracks(weak["light"]),
        "strongLight": tracks(strong["light"]),
    }


def multiply(a, b):
    """Two places [x y z qx qy qz qw], the second inside the first."""
    def spin(p, q):
        (a, b, c, d), (e, f, g, h) = p, q
        return [d * e + a * h + b * g - c * f, d * f - a * g + b * h + c * e, d * g + a * f - b * e + c * h, d * h - a * e - b * f - c * g]
    q = a[3:7]
    moved = spin(spin(q, [*b[:3], 0]), [-q[0], -q[1], -q[2], q[3]])
    return [a[i] + moved[i] for i in range(3)] + spin(q, b[3:7])


def inverse(a):
    q = [-a[3], -a[4], -a[5], a[6]]
    return multiply([0, 0, 0, *q], [-a[0], -a[1], -a[2], 0, 0, 0, 1])


def rest_places(path):
    """Where each part stands in a .glb, for the parts that are turned or moved there."""
    raw = (ASSETS / path).read_bytes()
    nodes = json.loads(raw[20:20 + int.from_bytes(raw[12:16], "little")])["nodes"]
    return {n["name"]: [*n.get("translation", (0, 0, 0)), *n.get("rotation", (0, 0, 0, 1))] for n in nodes}


def bulb_pop():
    pop = load("bulbs/anim-pop.json")
    dead = {}
    for name, rows in pop["dead"].items():
        gone = next(i for i, row in enumerate(rows) if row[7] == 0)
        dead[name] = rows[:gone + 1]
    return "A bulb leaves the machine, screws itself into its socket and lights. All from the seat of the socket.", """{
	fps: number,
	marks: {
		top: number, shoot: number, underSocket: number, seated: number, on: number,
		deadLoose: number, deadLands: number,
	},
	tracks: { [string]: string },
	dead: { [string]: string },
	glow: string,
}""", {
        "fps": pop["fps"],
        "marks": {k: pop["marks"][k] for k in ("top", "shoot", "underSocket", "seated", "on", "deadLoose", "deadLands")},
        "tracks": tracks(pop["tracks"]),
        "dead": tracks(dead),
        "glow": track(pop["glow"]),
    }


def bulb_loops():
    """Every row becomes a movement of the part as it stands in its bulb, so all three play the same way."""
    def loop(frames, start, table):
        return {"frames": frames, "start": start, "tracks": tracks(table)}
    moth, guard, window = (load(f"bulbs/anim-{n}.json") for n in ("moth", "guard", "window"))
    rest = rest_places("bulbs/Moth.glb")
    moths = {n: [multiply(row, inverse(rest[n])) for row in rows] for n, rows in moth["tracks"].items()}
    neck = [*rest_places("bulbs/Window.glb")["Window_Head"][:3], 0, 0, 0, 1]
    looks = {n: [multiply(multiply(neck, row), inverse(neck)) for row in rows[765:958]] for n, rows in window["tracks"].items()}
    flicker = load("bulbs/anim-switchboard.json")
    return "What goes on inside three of the lit bulbs, and how the Switchboard's flickers.", """{
	fps: number,
	loops: { [string]: { frames: number, start: number, tracks: { [string]: string } } },
	flicker: { glow: string, room: string },
}""", {
        "fps": 30,
        "loops": {
            "Moth": loop(moth["frames"], 0, moths),
            "Guard": loop(guard["frames"], 0, guard["tracks"]),
            "Window": loop(window["frames"], 765, looks),
        },
        "flicker": {"glow": track(flicker["glow"]), "room": track(flicker["room"])},
    }


def shorter(rows):
    """Without the still frames at the end, except one."""
    end = len(rows)
    while end > 1 and rows[end - 2] == rows[-1]:
        end -= 1
    return rows[:end]


def case_hits():
    hit = load("luggage/anim-hit.json")
    return "How a case on floor three takes a blow: five of them, 0.7 seconds apart. The blow pushes towards -Z.", """{
	fps: number,
	tracks: { [string]: string },
}""", {"fps": hit["fps"], "tracks": {k: track(hit[k]["track"]) for k in ("suitcase", "trunk")}}


def case_bursts():
    data = {}
    for kind, name in (("suitcase", "burst"), ("trunk", "trunk-burst")):
        burst = load(f"luggage/anim-{name}.json")
        marks = burst["marks"]
        data[kind] = {
            "fps": burst["fps"],
            "opens": marks["pieces_model"] - marks["burst"],
            "spill": marks["spill"],
            "middle": burst["middle"],
            "pieces": {n: track(shorter(rows)) for n, rows in burst["pieces"].items()},
        }
    return "How a case breaks: seconds from the last blow until its pieces come apart and its things spill, and every piece's flight.", """{
	[string]: {
		fps: number,
		opens: number,
		spill: number,
		middle: { [string]: { number } },
		pieces: { [string]: string },
	},
}""", data


def chute_flaps():
    """Only the first case through, fading into stillness before the second one of the recording."""
    flaps = load("luggage-room/anim-flaps.json")
    first, last, fade = 24, 88, 24
    table = {}
    for name, rows in flaps["objects"].items():
        if name.startswith("Flap"):
            out = []
            for i in range(first, last + 1):
                k = min(1, (last - i) / fade)
                q = [v * k for v in rows[i][3:6]]
                out.append([v * k for v in rows[i][:3]] + q + [(1 - sum(v * v for v in q)) ** .5])
            table[name] = out
    return "The chute's rubber flaps when a case comes through, each about the rod it hangs from.", """{
	fps: number,
	tracks: { [string]: string },
}""", {"fps": flaps["fps"], "tracks": tracks(table)}


def lamp_swing():
    lamp = load("luggage-room/anim-lamp.json")
    start = round(lamp["marks"]["blow"] * lamp["fps"])
    return "The hanging lamp after a trunk bursts: the cable about its hook, and the shade about the loop below it.", """{
	fps: number,
	tracks: { [string]: string },
}""", {"fps": lamp["fps"], "tracks": {n: track(rows[start:]) for n, rows in lamp["objects"].items()}}


def flutter():
    data = load("pickups/anim-flutter.json")
    things = {n.capitalize(): {"lands": t["lands"], "parts": tracks(t["parts"])} for n, t in data["things"].items()}
    return "Clothes and letters fluttering down from a burst case, part by part, from the floor under it.", """{
	fps: number,
	things: { [string]: { lands: number, parts: { [string]: string } } },
}""", {"fps": data["fps"], "things": things}


def elevator_doors():
    """How far shut each leaf is, from 0 to 1, and the needle's degrees from where it rests."""
    import math
    doors = load("elevator/anim-doors.json")
    rows, marks = doors["tracks"], doors["marks"]
    needle = rows["DialArrow"][round(marks["needle"] * doors["fps"]):]
    return "The elevator's doors shutting, and the needle over them swinging on to floor four.", """{
	fps: number,
	left: string,
	right: string,
	needle: string,
}""", {
        "fps": doors["fps"],
        "left": track(shorter([row[0] / 3.25 for row in rows["DoorLeft"]])),
        "right": track(shorter([row[0] / -3.25 for row in rows["DoorRight"]])),
        "needle": track([math.degrees(2 * math.atan2(row[5], row[6])) for row in needle]),
    }


def body(name):
    """One movement of the whole body. A turn is only its x y z: its w is never negative and follows from them."""
    def make():
        clip = load(f"character-animations/anim-{name}.json")
        joints = {}
        for joint in clip["keys"][0]["joints"]:
            turns = []
            for key in clip["keys"]:
                q = key["joints"][joint][3:7]
                turns.append([v if q[3] >= 0 else -v for v in q[:3]])
            joints[joint] = track(turns)
        shape = ["fps: number", "frames: number", "marks: { [string]: number }", "hips: string", "joints: { [string]: string }"]
        data = {
            "fps": clip["fps"],
            "frames": clip["frames"],
            "marks": clip["marks"],
            "hips": track([key["joints"]["Root"][:3] for key in clip["keys"]]),
            "joints": joints,
        }
        if "wrenchYaw" in clip:
            shape.append("yaw: string")
            data["yaw"] = track(clip["wrenchYaw"])
        if "handleDegrees" in clip:
            shape += ["turns: number", "handle: string"]
            data["turns"] = clip["turns"]
            data["handle"] = track(clip["handleDegrees"])
        if "handle" in clip.get("props", {}):
            shape.append("props: { [string]: string }")
            data["props"] = tracks(clip["props"])
        return ABOUT[name], "{\n" + "".join(f"\t{line},\n" for line in shape) + "}", data
    return make


ABOUT = {
    "crank-slow": "Cranking at the slowest level: two turns of the handle.",
    "crank-fast": "Cranking at the fastest level: three turns of the handle.",
    "wrench-right": "A swing of the wrench from the right.",
    "wrench-overhead": "A swing of the wrench over the head.",
    "wrench-trunk": "A swing of the wrench at the heavy trunk, with both hands.",
    "carry-idle": "Standing with the wrench. Once a round it is hitched up.",
    "carry-walk": "Running with the wrench: two steps.",
    "ghost-sweep": "The sweeper pushing its broom: one stroke, two steps.",
    "ghost-pour": "The sweeper sweeping on the spot while its load falls through the grate.",
    "ghost-lean": "The sweeper leaning on its broom.",
    "ghost-walk": "The sweeper walking, its broom over the shoulder: two steps.",
    "pay-button": "Paying at an elevator's call button.",
    "pay-lock": "Paying at the lock of floor three's gate.",
    "badge-common": "At the badge press: a common badge.",
    "badge-rare": "At the badge press: a rare badge.",
}


MAKE = {
    "MachineShake": machine_shake,
    "BulbPop": bulb_pop,
    "BulbLoops": bulb_loops,
    "CaseHits": case_hits,
    "CaseBursts": case_bursts,
    "ChuteFlaps": chute_flaps,
    "LampSwing": lamp_swing,
    "Flutter": flutter,
    "ElevatorDoors": elevator_doors,
    **{"body/" + "".join(word.capitalize() for word in name.split("-")): body(name) for name in ABOUT},
}
for name in sys.argv[1:] or MAKE:
    about, shape, data = MAKE[name]()
    text = f"-- {about}\n-- Made by scripts/moves.py from the model's own recording; don't edit by hand.\nlocal data: {shape} = {lua(data)}\nreturn data\n"
    (OUT / f"{name}.luau").write_text(text, encoding="utf8", newline="\n")
    print(name, len(text))
