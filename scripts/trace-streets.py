# Traces Leonida's streets and highways from the GTADB map tiles into our own lines (scripts/geo/leonida-streets.json).
# Tiles: "GTA VI Map Tiles (CC BY 4.0), https://map.gtadb.org" (github.com/rolux/gtadb.org, maps/tiles/6/day), zoom 4.
# Needs numpy, pillow, scipy and scikit-image. Run trace-coast.py first: the lines use its transform.
import json, os, sys, urllib.request
import numpy as np
from PIL import Image
from scipy import ndimage
from skimage import measure, morphology

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CACHE = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, ".cache", "gtadb-tiles-4")
OUT = os.path.join(ROOT, "scripts", "geo", "leonida-streets.json")
URL = "https://raw.githubusercontent.com/rolux/gtadb.org/HEAD/maps/tiles/6/day/4/4,{y},{x}.jpg"
X0, X1, Y0, Y1, T = 8, 42, 8, 52, 128       # tile range; each 256 px tile is halved to 128 to fit in memory

def paved(a):
    a = a.astype(np.int16); r, b = a[..., 0], a[..., 2]; lo, hi = a.min(-1), a.max(-1)
    return ((lo > 192) & (hi - lo < 26)) | ((r > 205) & (a[..., 1] > 200) & (b > 160) & (r - b < 60) & (r >= b))

os.makedirs(CACHE, exist_ok=True)
road = np.zeros(((Y1 - Y0) * T, (X1 - X0) * T), bool)
gold = np.zeros_like(road)                  # the map draws highways pale yellow and streets pale grey
for y in range(Y0, Y1):
    for x in range(X0, X1):
        f = os.path.join(CACHE, f"4,{y},{x}.jpg")
        if not os.path.exists(f): urllib.request.urlretrieve(URL.format(y=y, x=x), f)
        a = np.asarray(Image.open(f).convert("RGB")); ok = paved(a); m = ok.astype(np.uint8)
        g = (ok & (a[..., 2].astype(np.int16) < a[..., 1] - 5)).astype(np.uint8)
        gold[(y - Y0) * T:(y - Y0 + 1) * T, (x - X0) * T:(x - X0 + 1) * T] = g.reshape(T, 2, T, 2).sum((1, 3)) >= 2
        road[(y - Y0) * T:(y - Y0 + 1) * T, (x - X0) * T:(x - X0 + 1) * T] = m.reshape(T, 2, T, 2).sum((1, 3)) >= 2

road = ndimage.binary_closing(road, morphology.disk(2))            # join the two sides of a divided road
lab, n = ndimage.label(road, np.ones((3, 3)))
size = np.bincount(lab.ravel()); size[0] = 0
road = (size >= 260)[lab]; del lab                                  # drop roofs, boats and specks
holes, n = ndimage.label(~road); hs = np.bincount(holes.ravel()); hs[0] = 0
road |= (hs < 30)[holes]; del holes
near_gold = ndimage.binary_dilation(ndimage.binary_opening(gold, np.ones((2, 2))), morphology.disk(2)); del gold
sk = morphology.skeletonize(road)
sk[:, :1] = sk[:, -1:] = False; sk[:1] = sk[-1:] = False

# walk the one pixel wide network from junction to junction
px = {tuple(p) for p in np.argwhere(sk).tolist()}
D4, D8 = ((0, 1), (1, 0), (0, -1), (-1, 0)), ((1, 1), (1, -1), (-1, 1), (-1, -1))
def near(p):
    a = [(p[0] + y, p[1] + x) for y, x in D4 if (p[0] + y, p[1] + x) in px]
    # a diagonal step counts only when no straight neighbour already leads there
    return a + [(p[0] + y, p[1] + x) for y, x in D8 if (p[0] + y, p[1] + x) in px and (p[0] + y, p[1]) not in px and (p[0], p[1] + x) not in px]
nb = {p: near(p) for p in px}
nodes = {p for p in px if len(nb[p]) != 2}
chains, used = [], set()
def walk(a, b):
    path = [a, b]; used.add((a, b)); used.add((b, a))
    while path[-1] not in nodes:
        nxt = [q for q in nb[path[-1]] if q != path[-2] and (path[-1], q) not in used]
        if not nxt: break
        used.add((path[-1], nxt[0])); used.add((nxt[0], path[-1])); path.append(nxt[0])
    return path
for a in nodes:
    for b in nb[a]:
        if (a, b) not in used: chains.append(walk(a, b))
for a in px - nodes:
    if not any((a, b) in used for b in nb[a]): chains.append(walk(a, nb[a][0]))

# short dead ends are driveways and noise from the thinning; take them off twice, since one can hide another
for _ in range(2):
    ends = {}
    for c in chains:
        for e in (c[0], c[-1]): ends[e] = ends.get(e, 0) + 1
    chains = [c for c in chains if len(c) >= 16 or (ends[c[0]] > 1 and ends[c[-1]] > 1)]

t = json.load(open(os.path.join(ROOT, "scripts", "geo", "leonida-geo.json")))["transform"]
def plane(p):
    return [round(((p[1] + X0 * T) * 4 - 16384) * t["ax"] + t["bx"], 1), round((16384 - (p[0] + Y0 * T) * 4) * t["ay"] + t["by"], 1)]

# join chains that carry straight on, so a long road is one line
def join(lines):
    at = {}
    for i, l in enumerate(lines):
        for e in (0, -1): at.setdefault(l[e], []).append((i, e))
    gone, out = set(), []
    def heading(l, e):
        a, b = (l[0], l[min(8, len(l) - 1)]) if e == 0 else (l[-1], l[max(-9, -len(l))])
        v = np.array(b, float) - a; return v / (np.hypot(*v) or 1)
    for i, l in sorted(enumerate(lines), key=lambda x: -len(x[1])):
        if i in gone: continue
        gone.add(i); l = list(l)
        for e in (-1, 0):
            while True:
                h = heading(l, e); best = None
                for j, f in at.get(l[e], []):
                    if j in gone: continue
                    d = float(h @ heading(lines[j], f))
                    if d < -.8 and (best is None or d < best[0]): best = (d, j, f)
                if not best: break
                _, j, f = best; gone.add(j); m = lines[j] if f == 0 else lines[j][::-1]
                l = l + m[1:] if e == -1 else m[::-1][:-1] + l
        out.append(l)
    return out
wide = lambda c: float(np.mean([near_gold[p] for p in c])) >= .6
# a highway belongs to the main network; a yellow car park or runway on its own is drawn as a street
big = [c for c in chains if wide(c)]
root = {}
def find(p):
    while root.setdefault(p, p) != p: root[p] = root[root[p]]; p = root[p]
    return p
for c in big: root[find(c[0])] = find(c[-1])
total = {}
for c in big: total[find(c[0])] = total.get(find(c[0]), 0) + len(c)
top = max(total.values())
hw = [c for c in big if total[find(c[0])] >= max(250, top * .02)]; ids = {id(c) for c in hw}
roads = {"highways": join(hw), "streets": join([c for c in chains if id(c) not in ids])}
res = {"source": "GTA VI Map Tiles (CC BY 4.0), https://map.gtadb.org. Traced and simplified; changes made."}
for k, ls in roads.items():
    res[k] = []
    for l in ls:
        p = [plane(q) for q in measure.approximate_polygon(np.array(l, float), 0.9).astype(int).tolist()]
        if len(p) > 1 and (p[0] != p[-1] or len(p) > 3): res[k].append(p)
    res[k].sort(key=lambda l: (l[0][1], l[0][0], len(l)))
json.dump(res, open(OUT, "w"), separators=(",", ":"))
for k in roads: print(k, len(res[k]), "lines", sum(map(len, res[k])), "points")
print(os.path.getsize(OUT) // 1024, "KB")
