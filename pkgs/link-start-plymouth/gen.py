# Génère les images du thème : traits lumineux colorés (plusieurs tailles),
# halo central, carré blanc (flash) et carré sombre (panneau).
# Les traits sont dessinés à l'horizontale au centre d'une image CARRÉE :
# Plymouth fait tourner les images sans les agrandir.
import sys
from PIL import Image, ImageDraw, ImageFilter

out = sys.argv[1]

COULEURS = {
    "cyan": (80, 210, 255),
    "bleu": (70, 120, 255),
    "violet": (170, 100, 255),
    "rose": (255, 90, 210),
    "rouge": (255, 80, 80),
    "orange": (255, 165, 50),
    "jaune": (255, 235, 90),
    "vert": (90, 255, 150),
    "blanc": (235, 245, 255),
}
TAILLES = {"s": 96, "m": 192, "l": 320}

for nom, (r, g, b) in COULEURS.items():
    for t, n in TAILLES.items():
        long = int(n * 0.86)
        x0 = (n - long) // 2
        ep = max(1, n // 80)  # épaisseur du cœur
        halo = Image.new("RGBA", (n, n), (0, 0, 0, 0))
        coeur = Image.new("RGBA", (n, n), (0, 0, 0, 0))
        dh, dc = ImageDraw.Draw(halo), ImageDraw.Draw(coeur)
        for i in range(long):
            f = (i / long) ** 1.6  # queue transparente côté centre, tête brillante
            x = x0 + i
            dh.line([(x, n // 2 - ep * 2), (x, n // 2 + ep * 2)], fill=(r, g, b, int(200 * f)))
            w = (r + 255 * 2) // 3, (g + 255 * 2) // 3, (b + 255 * 2) // 3
            dc.line([(x, n // 2 - ep // 2), (x, n // 2 + ep // 2)], fill=(*w, int(255 * f)))
        halo = halo.filter(ImageFilter.GaussianBlur(max(1.5, n / 70)))
        Image.alpha_composite(halo, coeur).save(f"{out}/trait-{nom}-{t}.png")

# Halo central : dégradé radial blanc → transparent
n = 512
im = Image.new("RGBA", (n, n), (0, 0, 0, 0))
px = im.load()
for y in range(n):
    for x in range(n):
        d = ((x - n / 2) ** 2 + (y - n / 2) ** 2) ** 0.5 / (n / 2)
        if d < 1:
            a = (1 - d) ** 2.2
            px[x, y] = (225, 240, 255, int(255 * a))
im.save(f"{out}/halo.png")

Image.new("RGBA", (8, 8), (255, 255, 255, 255)).save(f"{out}/blanc.png")
Image.new("RGBA", (8, 8), (4, 8, 20, 200)).save(f"{out}/panneau.png")
