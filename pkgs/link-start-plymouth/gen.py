# Génère les images de l'animation (création originale) :
#   eclat-<n>.png  : éclat de couleurs vives sur fond blanc (20 images, 15/s)
#   tunnel-<n>.png : tunnel de lumière bleue, en boucle (12 images, 12/s)
#   gris.png, blanc.png : fonds unis (vérification des sens, flash)
# Petites images (960×540) : Plymouth les agrandit à la taille de l'écran.
import math
import random
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageOps

out = sys.argv[1]
W, H = 960, 540
SS = 2  # suréchantillonnage : bords nets mais lissés
CX, CY = W / 2, H / 2
R = math.hypot(W, H) / 2 + 30


def fond_radial(centre, milieu, bord):
    """Dégradé radial (centre → bord), à la taille de l'image."""
    g = Image.radial_gradient("L").resize((W, W), Image.BICUBIC).crop((0, (W - H) // 2, W, (W + H) // 2))
    img = ImageOps.colorize(g, black=centre, mid=milieu, white=bord)
    # Léger bruit (tramage) : évite les anneaux visibles dans le dégradé
    bruit = Image.effect_noise((W, H), 5).convert("RGB")
    img = ImageChops.add(img, bruit, scale=1.0, offset=-128)
    return img.convert("RGBA")


def coin(r, a, w):
    return (CX * SS + r * SS * math.cos(a), CY * SS + r * SS * math.sin(a))


def rayon(d, a, w_ext, r0, r1, couleur):
    """Trait en forme de coin, de r0 à r1, qui s'élargit vers l'extérieur."""
    w0 = w_ext * max(r0, 1) / R
    w1 = w_ext * r1 / R
    d.polygon([coin(r0, a - w0, 0), coin(r1, a - w1, 0), coin(r1, a + w1, 0), coin(r0, a + w0, 0)], fill=couleur)


def lisser(calque):
    return calque.resize((W, H), Image.LANCZOS)


# ── Éclat de couleurs sur fond blanc ─────────────────────────────────
VIVES = [
    (232, 20, 200),  # magenta
    (225, 228, 40),  # jaune
    (70, 232, 70),  # vert
    (40, 215, 215),  # cyan
    (205, 20, 35),  # rouge
    (25, 25, 30),  # noir
    (125, 125, 130),  # gris
    (245, 165, 185),  # rose
    (150, 60, 230),  # violet
]
rng = random.Random(2026)
blanc_fond = fond_radial((255, 255, 255), (246, 246, 246), (205, 205, 210))
coins = []
for _ in range(120):
    coins.append(
        dict(
            a=rng.uniform(0, 2 * math.pi),
            w=rng.uniform(0.03, 0.15),
            c=rng.choice(VIVES),
            t0=rng.uniform(0.05, 0.5),  # moment où il jaillit
            v=rng.uniform(0.9, 1.6),  # vitesse
            l=rng.uniform(0.45, 1.0),  # longueur
        )
    )
NE = 20
for f in range(NE):
    p = f / (NE - 1)
    calque = Image.new("RGBA", (W * SS, H * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(calque)
    # Début : petit amas de points de couleur au centre
    if p < 0.25:
        n = int(6 + 40 * p)
        for i in range(n):
            a = rng.uniform(0, 2 * math.pi)
            r = rng.uniform(0, 4 + 60 * p)
            s = rng.uniform(1.5, 3.5 + 8 * p) * SS
            x, y = coin(r, a, 0)
            d.ellipse([x - s, y - s, x + s, y + s], fill=rng.choice(VIVES))
    for k in coins:
        t = (p - k["t0"]) * k["v"]
        if t <= 0:
            continue
        r1 = R * 1.25 * min(1.0, t * 2.2) ** 1.4  # la pointe file vers l'extérieur
        # Fin : le blanc envahit l'écran depuis le centre
        fin = max(0.0, (p - 0.8) / 0.2)
        r0 = max(r1 - R * k["l"], 0) + R * 1.3 * fin**1.3
        if r1 - r0 > 2:
            rayon(d, k["a"], k["w"], r0, r1, k["c"])
    img = Image.alpha_composite(blanc_fond, lisser(calque))
    # Étincelle blanche au centre
    eclat = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    de = ImageDraw.Draw(eclat)
    taille = 10 + 30 * math.sin(math.pi * min(1, p * 1.2))
    for a in range(0, 360, 45):
        ar = math.radians(a + 10 * f)
        l = taille * (1.0 if a % 90 == 0 else 0.55)
        de.line([(CX, CY), (CX + l * math.cos(ar), CY + l * math.sin(ar))], fill=(255, 255, 255, 255), width=3)
    eclat = Image.alpha_composite(eclat.filter(ImageFilter.GaussianBlur(4)), eclat)
    img = Image.alpha_composite(img, eclat)
    img.convert("RGB").save(f"{out}/eclat-{f}.png", optimize=True)

# ── Tunnel de lumière bleue (boucle) ────────────────────────────────
BLEUS = [
    (255, 255, 255),
    (205, 245, 255),
    (120, 225, 255),
    (60, 190, 255),
    (40, 120, 245),
    (20, 70, 210),
]
fond_bleu = fond_radial((235, 250, 255), (70, 190, 250), (12, 45, 165))
traits = []
for _ in range(150):
    traits.append(
        dict(
            a=rng.uniform(0, 2 * math.pi),
            w=rng.uniform(0.006, 0.045),
            c=rng.choice(BLEUS),
            ph=rng.random(),  # position dans le cycle
            l=rng.uniform(0.25, 0.8),
            al=rng.randint(110, 230),
        )
    )
NT = 12


def rendre_tunnel(f, n=NT):
    """Image n° f (sur n) du tunnel, à la taille courante (W × H)."""
    e = W / 960  # facteur d'échelle (flous, cœur blanc)
    calque = Image.new("RGBA", (W * SS, H * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(calque)
    for t in traits:
        ph = (t["ph"] + f / n) % 1.0  # boucle parfaite
        r1 = R * 1.3 * ph**1.6
        r0 = max(0.0, r1 - R * t["l"] * (0.3 + ph))
        if r1 - r0 > 2:
            rayon(d, t["a"], t["w"], r0, r1, (*t["c"], t["al"]))
    traits_img = lisser(calque)
    lueur = traits_img.filter(ImageFilter.GaussianBlur(6 * e))  # halo autour des traits
    img = Image.alpha_composite(fond_bleu, lueur)
    img = Image.alpha_composite(img, traits_img)
    # Cœur blanc qui palpite
    c = int(360 * e)
    coeur = Image.radial_gradient("L").resize((c, c))
    coeur = ImageOps.invert(coeur).point(lambda v: max(0, v - 70) * 255 // 185)
    puls = 0.85 + 0.15 * math.sin(2 * math.pi * f / n)
    coeur = coeur.point(lambda v: int(v * puls))
    blanc = Image.new("RGBA", (c, c), (255, 255, 255, 0))
    blanc.putalpha(coeur)
    calque_coeur = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    calque_coeur.paste(blanc, (int(CX - c / 2), int(CY - c / 2)))
    return Image.alpha_composite(img, calque_coeur)


for f in range(NT):
    rendre_tunnel(f).convert("RGB").save(f"{out}/tunnel-{f}.png", optimize=True)

# ── Bandeau sombre derrière « Bienvenue » (lisible sur le cœur blanc) ──
bande = Image.new("RGBA", (512, 64), (0, 0, 0, 0))
pb = bande.load()
for x in range(512):
    a = int(150 * math.sin(math.pi * x / 511) ** 0.7)
    for y in range(64):
        v = 1 - abs(y - 31.5) / 32
        pb[x, y] = (8, 28, 110, int(a * min(1.0, v * 2.5)))
bande.save(f"{out}/bande.png")

# ── Les trois petits cercles du départ (fond blanc), 10 images ─────────
def cercle(d, x, y, r, couleur, ep):
    d.ellipse([x - r, y - r, x + r, y + r], outline=couleur, width=ep)


VIVES_ROND = [(232, 20, 200), (225, 228, 40), (70, 232, 70), (40, 215, 215), (205, 20, 35)]
for f in range(10):
    p = f / 9
    calque = Image.new("RGBA", (W * SS, H * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(calque)
    for dx in (-62, 0, 62):
        x, y = (CX + dx) * SS, CY * SS
        cercle(d, x, y, 15 * SS, (150, 150, 158, 255), 3 * SS)
        cercle(d, x, y, 7 * SS, (175, 175, 182, 255), 2 * SS)
    # Le cercle du milieu se remplit de couleurs qui tournent, puis jaillit
    x, y = CX * SS, CY * SS
    for k, c in enumerate(VIVES_ROND):
        debut = (k * 72 + f * 40) % 360
        d.pieslice([x - 13 * SS, y - 13 * SS, x + 13 * SS, y + 13 * SS], debut, debut + 72 * min(1.0, p * 1.6), fill=c)
    if p > 0.6:
        for k in range(14):
            a = 2 * math.pi * k / 14 + f
            l = (p - 0.6) * 260
            d.line([(x, y), (x + l * SS * math.cos(a), y + l * SS * math.sin(a))], fill=VIVES_ROND[k % 5], width=3 * SS)
    img = Image.alpha_composite(blanc_fond, lisser(calque))
    img.convert("RGB").save(f"{out}/points-{f}.png", optimize=True)


# ── Anneau « interface » pour la vérification des sens (bleu/violet, vert) ──
def anneau(couleurs, n=512):
    t = n * SS
    im = Image.new("RGBA", (t, t), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    c = t / 2
    r_rng = random.Random(7)
    rayons = [0.48, 0.43, 0.39, 0.34, 0.30, 0.25, 0.21]
    for i, rr in enumerate(rayons):
        r = rr * t
        ep = int(t * (0.012 + 0.018 * (i % 3 == 0)))
        col = couleurs[i % len(couleurs)]
        a0 = r_rng.uniform(0, 360)
        for _ in range(r_rng.randint(2, 4)):  # arcs interrompus
            span = r_rng.uniform(40, 150)
            d.arc([c - r, c - r, c + r, c + r], a0, a0 + span, fill=col + (235,), width=ep)
            a0 += span + r_rng.uniform(10, 40)
    for k in range(48):  # graduations
        a = 2 * math.pi * k / 48
        r1, r2 = 0.455 * t, (0.47 if k % 4 else 0.49) * t
        d.line([(c + r1 * math.cos(a), c + r1 * math.sin(a)), (c + r2 * math.cos(a), c + r2 * math.sin(a))],
               fill=couleurs[0] + (200,), width=max(2, t // 400))
    d.ellipse([c - 0.17 * t, c - 0.17 * t, c + 0.17 * t, c + 0.17 * t], fill=couleurs[-1] + (215,))
    d.ellipse([c - 0.12 * t, c - 0.12 * t, c + 0.12 * t, c + 0.12 * t], outline=(235, 250, 255, 230), width=t // 120)
    return im.resize((n, n), Image.LANCZOS)


anneau([(70, 200, 240), (40, 130, 225), (155, 115, 235), (110, 225, 250), (60, 165, 235)]).save(f"{out}/anneau.png")
anneau([(90, 235, 110), (40, 190, 80), (150, 245, 150), (60, 210, 100)], 256).save(f"{out}/anneau-vert.png")


# ── Boutons et panneaux (Langue, Identification, Enregistrement) ──────
def rectangle_arrondi(l, h, couleur, rayon, bord=None):
    im = Image.new("RGBA", (l * SS, h * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([0, 0, l * SS - 1, h * SS - 1], rayon * SS, fill=couleur,
                        outline=bord, width=(2 * SS if bord else 0))
    return im.resize((l, h), Image.LANCZOS)


rectangle_arrondi(320, 64, (30, 140, 205, 255), 12, (150, 220, 250, 255)).save(f"{out}/bouton.png")
rectangle_arrondi(320, 64, (60, 175, 235, 255), 12, (190, 240, 255, 255)).save(f"{out}/bouton-clair.png")
rectangle_arrondi(760, 300, (25, 135, 200, 245), 18, (130, 210, 245, 255)).save(f"{out}/panneau-bleu.png")
rectangle_arrondi(420, 50, (40, 150, 215, 255), 14, (160, 225, 250, 255)).save(f"{out}/onglet.png")
rectangle_arrondi(330, 40, (250, 252, 255, 255), 4).save(f"{out}/champ.png")
rectangle_arrondi(330, 40, (110, 215, 245, 255), 6).save(f"{out}/champ-nom.png")
rectangle_arrondi(170, 44, (30, 150, 215, 255), 20, (190, 240, 255, 255)).save(f"{out}/oui-non.png")
rectangle_arrondi(170, 44, (120, 225, 255, 255), 20, (255, 255, 255, 255)).save(f"{out}/oui-non-actif.png")
rectangle_arrondi(240, 60, (120, 210, 235, 220), 6).save(f"{out}/etiquette.png")

# ── Fonds unis ───────────────────────────────────────────────────────
fond_radial((150, 150, 152), (140, 140, 142), (105, 105, 108)).convert("RGB").save(f"{out}/gris.png")
Image.new("RGB", (8, 8), (255, 255, 255)).save(f"{out}/blanc.png")
Image.new("RGB", (8, 8), (0, 0, 0)).save(f"{out}/noir.png")

# ── Fond de l'écran de connexion : le même tunnel, en 1920×1080 ────────
W, H = 1920, 1080
CX, CY = W / 2, H / 2
R = math.hypot(W, H) / 2 + 60
fond_bleu = fond_radial((235, 250, 255), (70, 190, 250), (12, 45, 165))
rendre_tunnel(0).convert("RGB").save(f"{out}/connexion.png", optimize=True)

# ── Vidéos de déconnexion (jouées dans la session, juste avant l'arrêt) ──
# Arguments : gen.py <sortie> <utilisateur> <police grasse> <police> <dossier images>
if len(sys.argv) > 5:
    import os

    from PIL import ImageFont

    nom, police_grasse, police, dossier = sys.argv[2:6]
    W, H = 1280, 720
    CX, CY = W / 2, H / 2
    R = math.hypot(W, H) / 2 + 40
    fond_bleu = fond_radial((235, 250, 255), (70, 190, 250), (12, 45, 165))
    tunnel_hd = [rendre_tunnel(f) for f in range(NT)]
    f_titre = ImageFont.truetype(police_grasse, 66)
    f_sous = ImageFont.truetype(police, 30)
    bande_hd = bande.resize((980, 190), Image.BICUBIC)
    noir = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    blanc_hd = Image.new("RGBA", (W, H), (255, 255, 255, 255))

    def entre(x, a, b):
        return 0.0 if x <= a else 1.0 if x >= b else (x - a) / (b - a)

    def video(sortie, sous_titre):
        os.makedirs(sortie, exist_ok=True)
        for i in range(45):  # 12 images/s : 3,75 s
            t = i / 12
            img = tunnel_hd[NT - 1 - i % NT].copy()  # tunnel à l'envers : on « ressort »
            img = Image.blend(img, blanc_hd, 1 - entre(t, 0.0, 0.35))  # flash d'entrée
            a = entre(t, 0.3, 0.7) * (1 - entre(t, 2.4, 2.9))
            if a > 0:
                calque = Image.new("RGBA", (W, H), (0, 0, 0, 0))
                b = bande_hd.copy()
                b.putalpha(b.getchannel("A").point(lambda v: int(v * a)))
                calque.paste(b, (int(CX - 490), int(CY - 85)))
                d = ImageDraw.Draw(calque)
                d.text((CX + 3, CY - 22 + 3), "DÉCONNEXION", font=f_titre, anchor="mm", fill=(4, 16, 70, int(200 * a)))
                d.text((CX, CY - 22), "DÉCONNEXION", font=f_titre, anchor="mm", fill=(255, 255, 255, int(255 * a)))
                d.text((CX, CY + 45), sous_titre, font=f_sous, anchor="mm", fill=(225, 245, 255, int(255 * a)))
                img = Image.alpha_composite(img, calque)
            img = Image.blend(img, noir, entre(t, 2.5, 3.4))  # fondu au noir
            img.convert("RGB").save(f"{sortie}/{i:03d}.png")

    video(f"{dossier}/au-revoir", f"À bientôt, {nom}")
    video(f"{dossier}/redemarrage", f"Redémarrage… à tout de suite, {nom}")

    # Fond d'écran animé par défaut : le tunnel en boucle, 1920×1080,
    # 36 images (24/s → boucle de 1,5 s sans coupure)
    W, H = 1920, 1080
    CX, CY = W / 2, H / 2
    R = math.hypot(W, H) / 2 + 60
    fond_bleu = fond_radial((235, 250, 255), (70, 190, 250), (12, 45, 165))
    os.makedirs(f"{dossier}/fond-tunnel", exist_ok=True)
    for i in range(36):
        rendre_tunnel(i, 36).convert("RGB").save(f"{dossier}/fond-tunnel/{i:03d}.png")
