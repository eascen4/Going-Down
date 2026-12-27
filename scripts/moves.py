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


MAKE = {"MachineShake": machine_shake, "BulbPop": bulb_pop, "BulbLoops": bulb_loops}
for name in sys.argv[1:] or MAKE:
    about, shape, data = MAKE[name]()
    text = f"-- {about}\n-- Made by scripts/moves.py from the model's own recording; don't edit by hand.\nlocal data: {shape} = {lua(data)}\nreturn data\n"
    (OUT / f"{name}.luau").write_text(text, encoding="utf8", newline="\n")
    print(name, len(text))
