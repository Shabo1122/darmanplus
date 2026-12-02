"""Compare Figma exports and Flutter reference-viewport captures."""
import argparse
import json
from pathlib import Path

from PIL import Image, ImageDraw
import numpy as np

PAIRS = {
    'discovery': ('1688:651', 'discovery', [(24, 68, 369, 287), (10, 743, 383, 819)]),
    'search': ('1849:20547', 'search', [(24, 68, 369, 485)]),
    'portrait': ('1698:1536', 'portrait', [(68, 200, 326, 522)]),
    'auth': ('1845:10871', 'auth', [(24, 251, 369, 813)]),
    'chat': ('1716:1101', 'chat', [(11, 63, 382, 803)]),
    'splash-start': ('1800:9087', 'splashStart', [(24, 53, 369, 819)]),
    'splash-mid': ('1800:9206', 'splashMid', [(24, 53, 369, 819)]),
    'splash-end': ('1800:9325', 'splashEnd', [(24, 53, 369, 819)]),
}


def load(path):
    return Image.open(path).convert('RGBA').resize((393, 852), Image.Resampling.LANCZOS)


def flatten(img):
    base = Image.new('RGBA', img.size, 'white')
    base.alpha_composite(img)
    return base.convert('RGB')


def compare(root):
    out = root / 'Comparisons'
    out.mkdir(exist_ok=True)
    records = []
    for name, (node, flutter, boxes) in PAIRS.items():
        ref = root / 'Reference' / (name + '.png')
        view = root / 'Flutter' / (flutter + '.png')
        item = {'surface': name, 'figmaNode': node, 'viewport': [393, 852]}
        records.append(item)
        if not ref.is_file() or not view.is_file():
            item['status'] = 'missing capture'
            continue
        f, w = load(ref), load(view)
        f_rgb, w_rgb = flatten(f), flatten(w)
        pixels = np.asarray(f)
        mask = np.zeros((852, 393), dtype=bool)
        for x1, y1, x2, y2 in boxes:
            mask[y1:y2, x1:x2] = True
        mask &= pixels[:, :, 3] >= 253
        difference = np.abs(
            np.asarray(f_rgb, dtype='int16') - np.asarray(w_rgb, dtype='int16')
        )
        sample = difference[mask]
        item.update({
            'status': 'compared', 'contentRegions': boxes, 'comparedPixels': int(mask.sum()),
            'meanAbsoluteRgbDifference': round(float(sample.mean()), 3),
            'pixelsWithAnyChannelDeltaOver16Pct': round(float((sample.max(axis=1) > 16).mean()) * 100, 2),
        })
        pair = Image.new('RGB', (794, 875), '#ececec')
        d = ImageDraw.Draw(pair)
        d.text((4, 5), f'Figma {node}', fill='#222222')
        d.text((405, 5), 'Flutter at 393 x 852 dp', fill='#222222')
        pair.paste(f_rgb, (0, 23))
        pair.paste(w_rgb, (401, 23))
        pair.save(out / (name + '-side-by-side.png'))
        overlay = Image.blend(f_rgb, w_rgb, .5)
        overlay.save(out / (name + '-overlay.png'))
        transparent = w_rgb.convert('RGBA')
        transparent.putalpha(128)
        transparent.save(out / (name + '-flutter-layer.png'))
    (out / 'metrics.json').write_text(json.dumps(records, indent=2) + '\n', encoding='utf-8')
    print(json.dumps(records, indent=2))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('qa_dir', type=Path)
    compare(parser.parse_args().qa_dir)
