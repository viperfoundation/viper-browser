"""Viper Browser icon v2: six concepts composited on the real Viper Messenger logo pixels.
Run: nice -n 19 <python with PIL+numpy> make_icons.py  -> concept-*.png (1024, RGB, no alpha)."""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, '../../../../Viper/Assets.xcassets/AppIcon.appiconset/Icon-1024.png')
N = 1024
CX, CY = 648, 495          # pupil centre measured on the logo
IRIS_R = 185               # bright iris radius
SS = 2                     # supersampling for line art

BASE = np.asarray(Image.open(SRC).convert('RGB')).astype(np.float32) / 255.0
yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
R = np.hypot(xx - CX, yy - CY)


def blur(a, r):
    """Gaussian blur of an HxW or HxWx3 float array (PIL 'F' per channel)."""
    if a.ndim == 2:
        # PIL cannot blur mode 'F': FFT Gaussian on a zero-padded copy (no wrap-around)
        p = int(min(3 * r, 512))
        b = np.pad(a.astype(np.float32), p)
        fy = np.fft.fftfreq(b.shape[0])[:, None]
        fx = np.fft.rfftfreq(b.shape[1])[None, :]
        g = np.exp(-2 * (math.pi * r) ** 2 * (fx ** 2 + fy ** 2))
        out = np.fft.irfft2(np.fft.rfft2(b) * g, s=b.shape)
        return out[p:p + a.shape[0], p:p + a.shape[1]].astype(np.float32)
    return np.stack([blur(a[..., i], r) for i in range(a.shape[2])], -1)


def glow(mask, color, radii=((2, 1.0), (8, 0.8), (24, 0.6), (60, 0.45))):
    """Additive bloom of a 0..1 mask in an RGB colour."""
    acc = mask.copy()
    for r, w in radii:
        acc = acc + w * blur(mask, r) * (r ** 0.15)
    return acc[..., None] * np.array(color, np.float32)


def canvas():
    im = Image.new('L', (N * SS, N * SS), 0)
    return im, ImageDraw.Draw(im)


def done(im):
    return np.asarray(im.resize((N, N), Image.LANCZOS)).astype(np.float32) / 255.0


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def tonemap(img):
    # soft shoulder so bloom does not clip into flat white
    return 1 - np.exp(-np.maximum(img, 0) * 1.15)


def reframe(img):
    """Zoom 1.362x so the logo's off-centre eye sits in the middle of the icon (smallest zoom that fits)."""
    h = N / 1.362 / 2
    box = (CX - h, CY - h, CX + h, CY + h)
    return np.stack([np.asarray(Image.fromarray(img[..., i].astype(np.float32), 'F')
                                .resize((N, N), Image.BICUBIC, box=box)) for i in range(3)], -1)


def save(img, name):
    img = reframe(img)
    out = (np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8)
    Image.fromarray(out, 'RGB').save(os.path.join(HERE, name))
    print('wrote', name)


def globe_lines(cx, cy, r, tilt=0.38, spin=0.3, n_mer=8, n_par=5, width=3, back=0.25):
    """Wireframe globe (orthographic). Returns (front mask, back mask, node list)."""
    f_im, f = canvas()
    b_im, b = canvas()
    ct, st = math.cos(tilt), math.sin(tilt)

    def proj(lat, lon):
        x = math.cos(lat) * math.sin(lon + spin)
        y = math.sin(lat)
        z = math.cos(lat) * math.cos(lon + spin)
        y2, z2 = y * ct - z * st, y * st + z * ct
        return (cx + r * x) * SS, (cy - r * y2) * SS, z2

    def poly(pts):
        for (x0, y0, z0), (x1, y1, z1) in zip(pts, pts[1:]):
            (f if (z0 + z1) > 0 else b).line([(x0, y0), (x1, y1)], fill=255, width=width * SS)

    for i in range(n_mer):
        lon = math.pi * i / n_mer
        poly([proj(math.radians(a - 90), lon) for a in range(0, 361, 3)] + [])
        poly([proj(math.radians(a - 90), lon + math.pi) for a in range(0, 181, 3)])
    for j in range(1, n_par + 1):
        lat = math.pi * (j / (n_par + 1) - 0.5)
        poly([proj(lat, math.radians(a)) for a in range(0, 361, 3)])
    # outline
    f.ellipse([(cx - r) * SS, (cy - r) * SS, (cx + r) * SS, (cy + r) * SS], outline=255, width=width * SS)
    nodes = []
    rng = np.random.default_rng(7)
    for _ in range(26):
        lat, lon = math.asin(rng.uniform(-0.9, 0.9)), rng.uniform(0, 2 * math.pi)
        x, y, z = proj(lat, lon)
        if z > 0.15:
            nodes.append((x / SS, y / SS, z))
    return done(f_im), done(b_im) * back, nodes


def network(nodes, width=2, k=2, node_r=6):
    """Lines between nearest nodes + node dots."""
    l_im, l = canvas()
    d_im, d = canvas()
    pts = np.array([(x, y) for x, y, *_ in nodes])
    for i, p in enumerate(pts):
        dist = np.hypot(*(pts - p).T)
        for j in np.argsort(dist)[1:k + 1]:
            l.line([tuple(p * SS), tuple(pts[j] * SS)], fill=200, width=width * SS)
    for x, y, *_ in nodes:
        rr = node_r * SS
        d.ellipse([x * SS - rr, y * SS - rr, x * SS + rr, y * SS + rr], fill=255)
    return done(l_im), done(d_im)


def iris_boost(img, amount=0.6, tint=(0.55, 1.0, 0.35)):
    """Lift the logo's iris so the eye reads at 60 px."""
    m = smooth(IRIS_R * 1.25, IRIS_R * 0.55, R)
    return img * (1 + amount * m[..., None] * np.array(tint))


def vignette(img, strength=0.55, r0=380, r1=760):
    v = 1 - strength * smooth(r0, r1, np.hypot(xx - 512, yy - 512))
    return img * v[..., None]


EMER = (0.25, 1.0, 0.55)
CYAN = (0.25, 0.85, 1.0)
WHITE = (1.0, 1.0, 0.95)


# ---------------------------------------------------------------- concepts

def portal_globe():
    """1. The slit dilates into a round portal; inside, a glowing wireframe TON-web globe."""
    img = vignette(iris_boost(BASE.copy(), 0.5))
    pr = 168
    hole = smooth(pr + 2, pr - 2, R)
    # deep space inside the pupil with a faint teal core
    space = np.stack([0.0 * R, 0.05 + 0.10 * smooth(pr, 0, R), 0.07 + 0.12 * smooth(pr, 0, R)], -1)
    img = img * (1 - hole[..., None]) + space * hole[..., None]
    gr = pr - 22
    front, back, nodes = globe_lines(CX, CY, gr, width=4)
    lines, dots = network(nodes, width=3, node_r=8)
    clip = hole
    img += glow(back * clip, EMER, ((3, 0.5),)) * 0.6
    img += glow(front * clip, EMER) * 1.1
    img += glow(lines * clip, CYAN, ((2, 0.6), (10, 0.5))) * 0.8
    img += glow(dots * clip, WHITE, ((3, 1.0), (10, 0.8), (30, 0.5))) * 1.0
    # portal rim: thin hot ring + wide halo spilling onto the iris
    rim = smooth(4, 0, np.abs(R - pr))
    img += glow(rim, (0.55, 1.0, 0.7), ((2, 1.0), (10, 0.9), (35, 0.7), (90, 0.5))) * 0.9
    return tonemap(img * 1.05)


def rift():
    """2. The slit is a rift of light: white-cyan energy pours out, a node web radiates over the iris."""
    img = vignette(iris_boost(BASE.copy(), 0.4))
    ax, ay = np.abs(xx - CX), np.abs(yy - CY)
    # lens (vesica) slit, slightly wider than the original
    half_w = 34 * np.sqrt(np.clip(1 - (ay / 215) ** 2, 0, 1))
    core = smooth(half_w + 2, half_w - 4, ax) * (ay < 215)
    img += glow(core, (0.7, 1.0, 0.9), ((3, 1.2), (12, 1.0), (40, 0.8), (110, 0.6))) * 1.0
    # radial node web from the slit
    rng = np.random.default_rng(3)
    nodes = []
    for _ in range(16):
        a = rng.uniform(0, 2 * math.pi)
        r = rng.uniform(110, 300)
        nodes.append((CX + r * math.cos(a) * 1.2, CY + r * math.sin(a) * 0.8))
    nodes += [(CX, CY - 200), (CX, CY + 200)]
    lines, dots = network(nodes, width=3, k=2, node_r=8)
    fade = smooth(420, 120, R)
    img += glow(lines * fade, CYAN, ((2, 0.6), (8, 0.5))) * 0.75
    img += glow(dots * fade, WHITE, ((3, 1.0), (10, 0.6), (25, 0.4))) * 0.9
    return tonemap(img)


def ring_portal():
    """3. A neon gateway ring frames the eye; the world outside the ring falls into shadow."""
    rr = 330
    img = iris_boost(BASE.copy(), 0.55)
    outside = smooth(rr - 10, rr + 40, R)
    img = img * (1 - 0.7 * outside[..., None])
    ring = smooth(7, 0, np.abs(R - rr))
    ang = np.arctan2(yy - CY, xx - CX)
    sweep = 0.55 + 0.45 * np.cos(ang + 2.3) ** 2  # brighter arc at top-left
    img += glow(ring * sweep, (0.4, 1.0, 0.75), ((2, 1.0), (10, 0.9), (30, 0.7), (80, 0.5))) * 0.9
    # nodes riding the ring
    nodes = [(CX + rr * math.cos(a), CY + rr * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 9)[:-1] + 0.2]
    _, dots = network(nodes, width=1, k=0, node_r=9)
    img += glow(dots, WHITE, ((3, 1.0), (12, 0.8), (35, 0.5))) * 1.0
    # two orbits: the eye becomes a planet inside the gateway
    o_im, o = canvas()
    o.ellipse([(CX - rr * 0.42) * SS, (CY - rr) * SS, (CX + rr * 0.42) * SS, (CY + rr) * SS], outline=255, width=4 * SS)
    orb = done(o_im)
    img += glow(orb, (0.4, 1.0, 0.75), ((2, 0.8), (10, 0.6), (30, 0.4))) * 0.55
    return tonemap(img)


def window_reflection():
    """4. A browser window (tabs + address bar) reflected on the glossy cornea."""
    img = vignette(iris_boost(BASE.copy(), 0.45))
    im, d = canvas()
    # window placed upper-left of pupil, as a cornea highlight
    x0, y0, w, h = 470, 330, 270, 190
    s = SS
    d.rounded_rectangle([x0 * s, y0 * s, (x0 + w) * s, (y0 + h) * s], radius=26 * s, outline=255, width=7 * s)
    d.line([(x0 * s, (y0 + 48) * s), ((x0 + w) * s, (y0 + 48) * s)], fill=255, width=5 * s)
    for i in range(3):
        cx = x0 + 28 + i * 26
        d.ellipse([(cx - 7) * s, (y0 + 17) * s, (cx + 7) * s, (y0 + 31) * s], fill=255)
    d.rounded_rectangle([(x0 + 112) * s, (y0 + 13) * s, (x0 + w - 22) * s, (y0 + 35) * s], radius=11 * s, fill=150)
    win = done(im)
    # bend the reflection onto a sphere (cornea): radial pinch around the pupil
    rad = np.hypot(xx - CX, yy - CY) / 260
    k = 1 + 0.35 * rad ** 2
    sx = np.clip(CX + (xx - CX) * k, 0, N - 1).astype(int)
    sy = np.clip(CY + (yy - CY) * k, 0, N - 1).astype(int)
    win = win[sy, sx] * smooth(300, 180, R)
    img += glow(win, (0.85, 1.0, 0.95), ((2, 0.6), (8, 0.4), (25, 0.25))) * 0.85
    # big soft specular sweep
    spec = np.exp(-(((xx - 560) / 160) ** 2 + ((yy - 400) / 90) ** 2))
    img += spec[..., None] * 0.12
    return tonemap(img)


def ton_blue():
    """5. The same logo relit in TON blue with a globe grid wrapped on the iris."""
    g = BASE.copy()
    lum = g.max(2)
    blue = np.stack([lum * 0.25, lum * 0.75, lum * 1.15], -1)
    t = smooth(260, 520, R)[..., None]
    img = vignette(blue * t + g * (1 - t))
    img = iris_boost(img, 0.5, (0.4, 1.0, 0.6))
    front, back, nodes = globe_lines(CX, CY, 300, width=5, n_mer=8, n_par=5, back=0.0)
    m = smooth(330, 260, R)
    img += glow(front * m, (0.35, 0.8, 1.0), ((2, 0.7), (10, 0.6), (30, 0.4))) * 0.85
    _, dots = network(nodes, width=1, k=0, node_r=9)
    img += glow(dots * m, WHITE, ((3, 1.0), (12, 0.6))) * 0.9
    return tonemap(img)


def planet_rise():
    """6. Zoom into the pupil: inside the dilated slit a planet's horizon rises with a dawn flare."""
    img = vignette(iris_boost(BASE.copy(), 0.45))
    ax, ay = np.abs(xx - CX), np.abs(yy - CY)
    half_w = 95 * np.sqrt(np.clip(1 - (ay / 250) ** 2, 0, 1))
    hole = smooth(half_w + 2, half_w - 2, ax) * (ay < 250)
    sky = np.stack([0.0 * R, 0.03 + 0.0 * R, 0.06 + 0.0 * R], -1)
    img = img * (1 - hole[..., None]) + sky * hole[..., None]
    # planet: big circle whose top edge sits at y = CY + 40
    pc_y, pr = CY + 40 + 420, 420
    pd = np.hypot(xx - CX, yy - pc_y)
    planet = smooth(pr + 1, pr - 1, pd)
    surf = np.stack([0.02 + 0 * R, 0.18 * smooth(pr, pr - 120, pd), 0.15 * smooth(pr, pr - 120, pd)], -1)
    img = img * (1 - (planet * hole)[..., None]) + (surf * (planet * hole)[..., None])
    limb = smooth(4, 0, np.abs(pd - pr)) * hole
    img += glow(limb, (0.5, 1.0, 0.8), ((2, 1.0), (10, 0.9), (30, 0.6))) * 0.9
    sun = np.exp(-(((xx - CX) / 22) ** 2 + ((yy - (CY + 40)) / 14) ** 2))
    img += glow(sun, WHITE, ((4, 1.0), (20, 0.9), (60, 0.7), (140, 0.5))) * 1.2
    # horizontal anamorphic streak
    streak = np.exp(-((yy - (CY + 40)) / 3) ** 2) * np.exp(-((xx - CX) / 330) ** 2)
    img += streak[..., None] * np.array((0.5, 1.0, 0.8)) * 0.8
    return tonemap(img)


CONCEPTS = {
    'concept-1-portal-globe.png': portal_globe,
    'concept-2-rift.png': rift,
    'concept-3-ring-portal.png': ring_portal,
    'concept-4-window-reflection.png': window_reflection,
    'concept-5-ton-blue.png': ton_blue,
    'concept-6-planet-rise.png': planet_rise,
}

if __name__ == '__main__':
    pick = sys.argv[1:] or list(CONCEPTS)
    for name in pick:
        img = CONCEPTS[name]()
        assert img.shape == (N, N, 3)
        save(img, name)
