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


MAKE = {"MachineShake": machine_shake}
for name in sys.argv[1:] or MAKE:
    about, shape, data = MAKE[name]()
    text = f"-- {about}\n-- Made by scripts/moves.py from the model's own recording; don't edit by hand.\nlocal data: {shape} = {lua(data)}\nreturn data\n"
    (OUT / f"{name}.luau").write_text(text, encoding="utf8", newline="\n")
    print(name, len(text))
