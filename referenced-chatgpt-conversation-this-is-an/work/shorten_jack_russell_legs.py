"""Encurta as pernas do Jack Russell (Personagem 1).

Remove linhas de pixels apenas na faixa das pernas e desce o corpo, mantendo
as patas na base do quadro de 112x92. Rode uma unica vez sobre os sprites
originais: cada execucao encurta as pernas de novo.

Uso: python shorten_jack_russell_legs.py PASTA_ORIGEM PASTA_DESTINO
"""
import sys
from pathlib import Path

from PIL import Image

# quadro: (primeira linha da faixa, linha final exclusiva, linhas removidas)
LEG_BANDS = {
    "idle_0": (73, 86, 8),
    "walk_0": (73, 82, 6),
    "walk_1": (71, 80, 7),
    "look_up_0": (73, 86, 8),
    "bark_0": (73, 86, 8),
    "bark_1": (72, 85, 8),
    "crouch_0": (80, 87, 3),
    "jump_prepare_0": (77, 87, 5),
    "jump_0": (67, 85, 8),
    "fall_0": (72, 82, 7),
    "land_0": (80, 87, 3),
    "land_1": (80, 87, 3),
}


def shorten(image, start, end, count):
    # Distribui as linhas removidas por toda a faixa para preservar as diagonais.
    removed = {start + int((i + 0.5) * (end - start) / count) for i in range(count)}
    kept = [y for y in range(image.height) if y not in removed]
    result = Image.new("RGBA", image.size, (0, 0, 0, 0))
    for index, y in enumerate(kept):
        row = image.crop((0, y, image.width, y + 1))
        result.paste(row, (0, index + len(removed)))
    return result


def main():
    source, target = Path(sys.argv[1]), Path(sys.argv[2])
    frames = {name: Image.open(source / f"{name}.png").convert("RGBA") for name in LEG_BANDS}
    target.mkdir(parents=True, exist_ok=True)
    for name, band in LEG_BANDS.items():
        shorten(frames[name], *band).save(target / f"{name}.png")


if __name__ == "__main__":
    main()
