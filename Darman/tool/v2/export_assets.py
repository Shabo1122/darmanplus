"""Export the V2 source paths from the verified Stage A Figma local copy."""
import argparse
import base64
from collections import defaultdict
from hashlib import sha256
from io import BytesIO
import json
from pathlib import Path
import struct
from zipfile import ZipFile

from PIL import Image

ARCHIVE_SHA256 = '81dab3de07fff45202d58263913a2cc5f4625d3c7532128196d7087f13cb6fdc'
GLYPHS = {
    'wordmark': '1688:732', 'splash_wordmark': '1800:9108',
    'discovery_search': '1688:1042', 'profile': '1756:8523',
    'discovery_next': '1688:691', 'verified': '1688:694',
    'doctors': '1688:714', 'medicines': '1688:718', 'wallet': '1688:722',
    'search_back': '1849:20570', 'header_back': '1845:10891',
    'portrait_fee': '1709:750', 'portrait_experience': '1709:755',
    'portrait_chat': '1709:759', 'auth_close': '1845:10910',
    'country_expand': '1845:10920', 'guest_profile': '1845:10897',
    'chat_back': '1716:1125', 'video': '1716:1135',
    'attach': '1793:7976', 'voice': '1793:7979', 'file': '1736:2611',
    'attachment_camera': '1750:6852',
    'attachment_gallery': '1750:6857', 'attachment_document': '1750:6862',
    'play_outgoing': '1730:2180', 'play_incoming': '1730:2222',
    'connected_chat': '1793:7965', 'connected_check': '1793:7968',
    'consult_request_send': '1793:7184',
    'consult_lock': '1793:6943',
    'consult_voice_lock': '1793:6949',
    'consult_video_lock': '1793:7155',
    'consult_video_disabled': '1793:7152',
    'consult_attach_disabled': '1793:6941',
    'consult_voice_disabled': '1793:6946',
    'consult_wallet': '1793:7164',
    'consult_add': '1793:7169',
    'consult_fee': '1793:7173',
    'waiting_track': '1793:7453',
    'store_mark': '1867:3772',
    'pending_schedule': '1716:1239',
    'pending_next': '1716:1244',
    'profile_edit': '1761:8900',
    'profile_photo_camera': '1761:9051',
    'profile_verified': '1761:8897',
    'profile_history': '1761:8905',
    'profile_settings': '1761:8914',
    'profile_support': '1761:8923',
    'support_agent': '1756:8203', 'support_whatsapp': '1756:8209',
    'reviews_preview_star': '1752:7194',
    'reviews_preview_next': '1752:7192',
    'review_star': '1752:7238', 'review_half_star': '1752:7246',
    'review_verified': '1752:7281',
    'profile_next': '1761:8909',
    'profile_privacy': '1756:8139',
    'profile_terms': '1756:8148',
    'profile_outbound': '1756:8143',
    'profile_logout': '1756:8159',
    'profile_delete': '1756:8168',
    'doctor_identity_verified': '1752:7168',
    'doctor_credentials': '1752:7183',
    'chat_send': '1716:1099',
    'history_doctor': '1756:8094',
    'onboarding_gender_check': '1845:11047',
    'onboarding_photo_next': '1845:15504',
    'onboarding_upload': '1849:21918',
    'doctor_review_clock': '1845:14707',
    'doctor_receipt_clock': '1845:11282',
    'wave_outgoing': '1730:2182', 'wave_incoming': '1730:2224',
    'specialty_general': '1688:611', 'specialty_cardio': '1688:615',
    'specialty_skin': '1688:619', 'specialty_child': '1688:623',
    'specialty_women': '1688:627', 'specialty_dental': '1688:631',
    'specialty_mental': '1688:634', 'specialty_eye': '1688:637',
    'specialty_cardio_selected': '1688:641',
}
WALLPAPERS = {
    'draft': '1741:3412', 'conversation': '1741:3547', 'attachments': '1750:6875',
    'request': '1793:6953', 'waiting_full': '1793:7193',
    'waiting_partial': '1793:7481', 'connected': '1793:7733',
    'medicines': '1862:2508',
}


def guid(value):
    return f'{value["sessionID"]}:{value["localID"]}'


def number(value):
    return str(value)


def rgb(color):
    return '#' + ''.join(f'{round(color[channel] * 255):02x}' for channel in 'rgb')


def paint_attributes(paint):
    if paint['type'] != 'SOLID' or paint.get('blendMode', 'NORMAL') != 'NORMAL':
        raise ValueError(f'Unsupported paint: {paint["type"]}')
    color = paint['color']
    opacity = paint.get('opacity', 1) * color.get('a', 1)
    return f'fill="{rgb(color)}" fill-opacity="{number(opacity)}"'


def matrix(node):
    t = node.get('transform')
    return ('matrix(' + ' '.join(number(t[k]) for k in ('m00', 'm10', 'm01', 'm11', 'm02', 'm12')) + ')') if t else None


class Canvas:
    def __init__(self, doc):
        self.nodes = {guid(node['guid']): node for node in doc['nodeChanges']}
        self.blobs = doc['blobs']
        self.children = defaultdict(list)
        for node in self.nodes.values():
            if parent := node.get('parentIndex'):
                self.children[guid(parent['guid'])].append(node)
        for children in self.children.values():
            children.sort(key=lambda n: n['parentIndex']['position'])

    def commands(self, index):
        blob = base64.b64decode(self.blobs[index]['bytes']['base64'])
        stream = []
        offset = 0
        formats = {0: ('Z', 0), 1: ('M', 2), 2: ('L', 2), 4: ('C', 6)}
        while offset < len(blob):
            command, count = formats[blob[offset]]
            offset += 1
            stream.append((command, struct.unpack_from(f'<{count}f', blob, offset)))
            offset += count * 4
        return stream

    def shape(self, node):
        geometry = []
        for layer in ('fill', 'stroke'):
            paths = node.get(layer + 'Geometry', [])
            paints = [p for p in node.get(layer + 'Paints', []) if p.get('visible', True)]
            for paint in reversed(paints):
                if not paths and layer == 'fill' and node['type'] in ('FRAME', 'ROUNDED_RECTANGLE'):
                    w, h = node['size']['x'], node['size']['y']
                    r = min(node.get('cornerRadius', 0), w / 2, h / 2)
                    geometry.append(f'<rect width="{w}" height="{h}" rx="{r}" {paint_attributes(paint)}/>')
                for path in paths:
                    commands = self.commands(path['commandsBlob'])
                    if not commands:
                        continue
                    d = ' '.join(' '.join([c, *(number(p) for p in points)]) for c, points in commands)
                    rule = 'evenodd' if path['windingRule'] == 'ODD' else 'nonzero'
                    geometry.append(f'<path d="{d}" fill-rule="{rule}" {paint_attributes(paint)}/>')
        return ''.join(geometry)

    def svg(self, node_id):
        definitions = []
        def render(node, position=True):
            if not node.get('visible', True):
                return ''
            n_id = guid(node['guid'])
            transform = matrix(node) if position else None
            attr = [f' opacity="{node["opacity"]}"'] if node.get('opacity', 1) != 1 else []
            if transform:
                attr.append(f' transform="{transform}"')
            shape = self.shape(node)
            # Boolean output already contains the union/subtraction paths.
            contents = '' if node['type'] == 'BOOLEAN_OPERATION' else ''.join(
                render(child) for child in self.children[n_id]
            )
            if contents and node.get('frameMaskDisabled') is False:
                w, h = node['size']['x'], node['size']['y']
                r = min(node.get('cornerRadius', 0), w/2, h/2)
                clip = 'n' + n_id.replace(':', '_')
                definitions.append(f'<clipPath id="{clip}"><rect width="{w}" height="{h}" rx="{r}"/></clipPath>')
                contents = f'<g clip-path="url(#{clip})">{contents}</g>'
            if not shape and not contents:
                return ''
            return f'<g{"".join(attr)}>{shape}{contents}</g>' if attr else shape + contents

        node = self.nodes[node_id]
        body = render(node, position=False)
        if not body:
            raise ValueError(f'Empty rendered geometry for {node_id}')
        w, h = node['size']['x'], node['size']['y']
        defs = f'<defs>{"".join(definitions)}</defs>' if definitions else ''
        return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}"><!-- Figma {node_id} -->{defs}{body}</svg>\n'

    def aperture(self, node_id):
        node = self.nodes[node_id]
        layer = node['fillGeometry']
        assert len(layer) == 1 and layer[0]['windingRule'] == 'ODD'
        t = node['transform']
        commands = []
        for command, points in self.commands(layer[0]['commandsBlob']):
            world = []
            for x, y in zip(points[::2], points[1::2]):
                world += [t['m00']*x + t['m01']*y + t['m02'], t['m10']*x + t['m11']*y + t['m12']]
            commands.append((command, world))
        return commands


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('decoded_canvas', type=Path)
    parser.add_argument('figma_archive', type=Path)
    args = parser.parse_args()
    if sha256(args.figma_archive.read_bytes()).hexdigest() != ARCHIVE_SHA256:
        raise ValueError('Source archive does not match the approved Stage A snapshot.')
    canvas = Canvas(json.loads(args.decoded_canvas.read_text(encoding='utf-8')))
    app = Path(__file__).resolve().parents[2]
    output = app / 'assets' / 'v2'
    for folder, inventory in [('icons', GLYPHS), ('wallpaper', WALLPAPERS)]:
        target = output / folder
        target.mkdir(parents=True, exist_ok=True)
        for name, node_id in inventory.items():
            (target / (name + '.svg')).write_text(canvas.svg(node_id), encoding='utf-8')

    fixture = app / 'tool' / 'v2' / 'fixtures'
    fixture.mkdir(exist_ok=True)
    with ZipFile(args.figma_archive) as archive:
        paint = canvas.nodes['1747:6778']['fillPaints'][0]
        image_id = base64.b64decode(paint['image']['hash']['base64']).hex()
        source = Image.open(BytesIO(archive.read(f'images/{image_id}')))
        transform = paint['transform']
        assert paint['imageScaleMode'] == 'STRETCH'
        assert transform['m01'] == transform['m10'] == 0
        left = source.width * transform['m02']
        top = source.height * transform['m12']
        right = left + source.width * transform['m00']
        bottom = top + source.height * transform['m11']
        size = canvas.nodes['1747:6778']['size']
        crop = source.resize(
            (round(3 * size['x']), round(3 * size['y'])),
            Image.Resampling.LANCZOS,
            (left, top, right, bottom),
        )
        crop.save(fixture / 'monitor.png')
        store = output / 'store'
        store.mkdir(exist_ok=True)
        for name, layer, frame in [
            ('medicines', '1872:3860', '1872:3859'),
            ('cosmetics', '1872:3864', '1872:3863'),
        ]:
            node = canvas.nodes[layer]
            paint = node['fillPaints'][0]
            assert paint['imageScaleMode'] == 'FIT'
            image_id = base64.b64decode(paint['image']['hash']['base64']).hex()
            source = Image.open(BytesIO(archive.read(f'images/{image_id}'))).convert('RGBA')
            w, h = node['size']['x'], node['size']['y']
            viewport = canvas.nodes[frame]['size']
            scale = min(w / source.width, h / source.height)
            x = node['transform']['m02'] + (w - source.width * scale) / 2
            y = node['transform']['m12'] + (h - source.height * scale) / 2
            tile = Image.new('RGBA', (round(viewport['x'] * 3), round(viewport['y'] * 3)), 'white')
            photo = source.resize((round(source.width * scale * 3), round(source.height * scale * 3)), Image.Resampling.LANCZOS)
            tile.paste(photo, (round(x * 3), round(y * 3)), photo)
            tile.convert('RGB').save(store / (name + '.png'), optimize=True)

    out = app / 'lib' / 'design_v2' / 'splash_shapes.dart'
    out.parent.mkdir(parents=True, exist_ok=True)
    parts = ['// Generated from the approved local Figma snapshot by tool/v2/export_assets.py.',
             'const splashAperture = [']
    for node_id in ('1800:9453', '1800:9455', '1800:9457'):
        parts.append(f'  [ // {node_id}')
        for cmd, points in canvas.aperture(node_id):
            if cmd == 'Z':
                parts.append('    <double>[],')
            else:
                parts.append(f'    <double>[{", ".join(map(number, points))}],')
        parts.append('  ],')
    parts += ['];', '']
    out.write_text('\n'.join(parts), encoding='utf-8')


if __name__ == '__main__':
    main()
