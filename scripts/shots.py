"""Packs the filmed cutscenes into the modules the game plays (src/shared/Shot.luau reads them).

    python scripts/shots.py [Opening RepairFirst RepairLater Gate]

Reads each scene's shot.json from Assets/GoingDown and writes src/client/shots/<name>.luau. The films are already in
Roblox's directions. Every column of numbers is stored as whole steps, as the change from the frame before, and then
pressed with Zstandard. Needs Python 3.14 or newer, for compression.zstd.
"""
import base64, json, math, os, sys
from compression import zstd

ASSETS = 'C:/Users/easce/Projects/Roblox/Assets/GoingDown/'
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'src', 'client', 'shots')
PLACE, TURN, JOINT, FINE, ANGLE = 2000, 50000, 8000, 5000, 100
JOINTS = ['Root', 'Waist', 'Neck'] + [s + j for s in ('Left', 'Right') for j in ('Shoulder', 'Elbow', 'Wrist', 'Hip', 'Knee', 'Ankle')]


class Film:
    def __init__(s, frames, cuts):
        s.frames, s.cuts, s.channels = frames, cuts, []

    def add(s, name, rows, scale, kind='blend'):
        "One channel: some numbers for every frame. A 'step' channel is never blended."
        rows = [r if isinstance(r, (list, tuple)) else [r] for r in rows]
        assert len(rows) == s.frames, name
        s.channels.append((name, len(rows[0]), scale, kind, rows))

    def turn(s, name, rows, scale):
        "A turn, kept on the same side from frame to frame, so that blending takes the short way."
        out, last = [], None
        for q in rows:
            n = math.sqrt(sum(v * v for v in q)); q = [v / n for v in q]
            if last and sum(a * b for a, b in zip(q, last)) < 0: q = [-v for v in q]
            out.append(q); last = q
        s.add(name, out, scale)

    def place(s, name, rows, turn=TURN):
        s.add(name, [r[:3] for r in rows], PLACE); s.turn(name + 'Turn', [r[3:7] for r in rows], turn)

    def camera(s, rows):
        s.place('camera', rows); s.add('view', [r[7] for r in rows], ANGLE)

    def body(s, name, keys):
        s.place(name, [k['root'] for k in keys], JOINT)
        for j in JOINTS:
            rows = [k['joints'][j] for k in keys]
            s.turn(name + '.' + j, [r[3:7] for r in rows], JOINT)
            if any(abs(v) > 1e-4 for r in rows for v in r[:3]): s.add(name + '@' + j, [r[:3] for r in rows], PLACE)

    def bytes(s):
        out = bytearray()
        for name, wide, scale, _, rows in s.channels:
            for k in range(wide):
                last, steps = 0, []
                for r in rows:
                    v = round(r[k] * scale); d = v - last; last = v
                    z = d * 2 if d >= 0 else -d * 2 - 1
                    assert z < 1 << 24, name
                    steps.append(z)
                for shift in (0, 8, 16): out += bytes(z >> shift & 255 for z in steps)
        return bytes(out)


def unwrap(values, around):
    "A light that starts again from below each time: let the number run on, and take the rest of it when playing."
    out, add, last = [], 0, None
    for v in values:
        if v is None: out.append(out[-1] if out else 0); continue
        if last is not None and v < last - around / 2: add += around
        out.append(v + add); last = v
    return out


def held(rows):
    "Rows with holes, the holes filled with what is nearest before (or the first one there is)."
    last = next(r for r in rows if r is not None); out = []
    for r in rows: last = r if r is not None else last; out.append(last)
    return out


def opening():
    d = json.load(open(ASSETS + 'opening-scene/shot.json')); R = d['rows']
    f = Film(len(R), [i for i in range(len(R) - 1) if R[i]['car'] != R[i + 1]['car']])
    col = lambda n: [r[n] for r in R]
    f.camera(col('camera')); f.add('look', col('look'), ANGLE); f.add('head', col('head'), 1000)
    f.add('holds', col('holds'), 1, 'step'); f.add('doors', col('doors'), FINE); f.add('needle', col('needle'), ANGLE)
    f.add('power', col('power'), 1000); f.add('lamps', col('lamps'), 1000)
    f.add('lightning', [r[0] for r in col('lightning')], 1000); f.add('bolt', [r[1] for r in col('lightning')], 1, 'step')
    p = col('passing'); f.add('passing', unwrap([(r[0] + 2) / 13 if r[1] else None for r in p], 1), FINE); f.add('passingLight', [r[1] for r in p], 1000)
    f.add('receiver', col('receiver'), FINE); f.add('draught', col('draught'), 1000); f.add('swing', col('swing'), ANGLE)
    f.add('glare', col('glare'), 1000); f.add('black', col('black'), 1000); f.add('car', col('car'), 1, 'step')
    f.body('body', d['body']['keys'])
    lists = dict(rings=d['rings'], lightnings=d['lightning'], dusts=[[e['at'], e['count']] for e in d['dust']], shakes=[[e['at'], e['strength']] for e in d['machine']])
    return f, d['marks'], lists, 'The opening: the player pries the doors open, sees the lobby die, falls a floor and jams.'


def repair(which, title):
    d = json.load(open(ASSETS + 'repair-scene/shot-%s.json' % which))
    n = d['frames']; f = Film(n, [round(t * 30) - 1 for t in d['cuts'] if t > 0])
    f.camera(d['camera']); f.add('shown', [(None, 'all', 'arm').index(s) for s in d['shown']], 1, 'step')
    f.place('wrench', held(d['wrench'])); f.add('wrenchSeen', [int(w is not None) for w in d['wrench']], 1, 'step')
    for k, scale in (('nut', ANGLE), ('doors', FINE), ('doorsNext', FINE), ('power', 1000), ('needle', ANGLE), ('cabin', FINE), ('chandelier', ANGLE)): f.add(k, d[k], scale)
    f.add('passing', unwrap([p and p[0] for p in d['passing']], 1), FINE); f.add('passingLight', [p[1] if p else 0 for p in d['passing']], 1000)
    f.body('body', d['keys'])
    return f, d['marks'], {}, title


def gate():
    d = json.load(open(ASSETS + 'gate-scene/shot.json')); f = Film(d['frames'], [round(t * 30) - 1 for t in d['cuts'].values() if t > 0])
    f.camera(d['camera']); f.body('body', d['player']); f.body('ghost', d['ghost'])
    for k in ('broomHead', 'broomHandle', 'key'): f.place(k, d[k], JOINT)
    f.add('gate', d['gate'], ANGLE); f.add('doors', d['doors'], FINE)
    for k, v in d['lights'].items(): f.add('light.' + k, v, 1000)
    f.add('faceLightAt', d['faceLightAt'], ANGLE)
    for k in ('black', 'ghostClear', 'ghostPallor'): f.add(k, d[k], 1000)
    for k in ('ghostSeen', 'keySeen'): f.add(k, d[k], 1, 'step')
    return f, d['marks'], d['beats'], 'The gate on floor three: into the luggage hall, the lights die, and the sweeper is there.'


SCENES = dict(Opening=opening, RepairFirst=lambda: repair('first', 'The first repair and the ride from floor one to floor two.'),
              RepairLater=lambda: repair('later', 'The later repair and the ride from floor two to floor three.'), Gate=gate)
num = lambda v: '%.6g' % v
def nest(v): return '{ ' + ', '.join(nest(x) for x in v) + ' }' if isinstance(v, list) else num(v)

for name in sys.argv[1:] or SCENES:
    f, marks, lists, title = SCENES[name]()
    raw = f.bytes(); text = base64.b64encode(zstd.compress(raw, options={zstd.CompressionParameter.compression_level: 22})).decode()
    src = f'''-- Made by scripts/shots.py from the approved film: don't edit.
-- {title}
return {{
	fps = 30,
	frames = {f.frames},
	-- The camera cuts after these frames, counted from zero.
	cuts = {{ {', '.join(map(str, f.cuts))} }},
	-- When things happen, in seconds.
	marks = {{
{chr(10).join(f'		{"finish" if k == "end" else k} = {num(v)},' for k, v in marks.items())}
	}} :: {{ [string]: number }},
	lists = {{
{chr(10).join(f'		{k} = {nest(v)},' for k, v in lists.items())}
	}} :: {{ [string]: {{ any }} }},
	-- What every frame holds: its name, how many numbers, how many steps each has to one, and whether it is
	-- blended between frames.
	channels = {{
{chr(10).join(f'		{{ name = "{n}", wide = {w}, scale = {s}, step = {"true" if k == "step" else "false"} }},' for n, w, s, k, _ in f.channels)}
	}},
	size = {len(raw)},
	data = "{text}",
}}
'''
    os.makedirs(OUT, exist_ok=True)
    open(os.path.join(OUT, name + '.luau'), 'w', encoding='utf8', newline='\n').write(src)
    print(name, f.frames, 'cuts', f.cuts, 'raw', len(raw), 'characters', len(src))
