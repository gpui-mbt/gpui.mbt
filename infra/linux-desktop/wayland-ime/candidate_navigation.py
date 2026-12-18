#!/usr/bin/python3
"""Gate native candidate-navigation captures before manual visual review.

This does not recognize candidate names or highlights in a bitmap. Its success
means only that complete, correlated evidence is ready for a person to inspect.
Run the existing native transport verifier separately first.
"""
import argparse
import json
from pathlib import Path
import re

import gpui_evidence as gpui

STEPS = (('space-1', 'space'), ('space-2', 'space'), ('up', 'Up'))


def verify(root):
    result = json.loads((root/'result.json').read_text())
    points = result.get('candidate_navigation', [])
    gpui.require([p['step'] for p in points] == [s for s, _ in STEPS],
                 'no ordered per-key candidate capture; legacy evidence is not candidate-selection proof')
    gpui.require(result.get('status') == 'passed' and result.get('native_executed') is True
                 and result.get('gpui_ime_verified') is True and result.get('cleanup', {}).get('verified') is True,
                 'underlying native GPUI run is not fully qualified')
    events_path = root/'events.jsonl'
    log_path = root/'gpui-snapshot.log'
    for path in (events_path, log_path):
        gpui.require(gpui.sha(path) == result['evidence_inputs'][path.name], 'transport input hash changed')
    events = [json.loads(line) for line in events_path.read_text().splitlines()]
    log = log_path.read_text()
    states = gpui.presented_states(log)
    base = gpui.validate_checkpoints(result['checkpoints'], states)
    wanted = []
    previous = base['kana-preedit']['presentation']
    previews = []
    images = []
    from PIL import Image, ImageChops, ImageDraw
    for point, (step, key) in zip(points, STEPS, strict=True):
        state = point['observer']
        gpui.require(state in states and previous < state['presentation'] <= base['conversion']['presentation']
                     and state['composing'] and state['commits'] == 0, 'wrong/reused preedit presentation')
        gpui.require(state['epoch'] == base['kana-preedit']['epoch'] and
                     state['committed'] == base['kana-preedit']['committed'], 'composition changed owner or already committed')
        frame = gpui.presentation_frame_ready(log, state['presentation'])
        gpui.require(frame['ready'] and frame == point['frame'], 'candidate frame is not a native presented callback')
        previous = state['presentation']
        previews.append(state['preview'])
        file = point['pixels']['file']
        gpui.require(re.fullmatch(r'candidate-' + step + r'-readiness-[1-9]\d*\.png', file) is not None,
                     'unsafe/wrong candidate frame path')
        png = root/file
        gpui.require(not png.is_symlink() and gpui.sha(png) == point['pixels']['sha256'],
                     'captured candidate image drift')
        with Image.open(png) as image:
            gpui.require(image.format == 'PNG' and image.size == (960, 640), 'wrong candidate PNG geometry')
            image.verify()
        with Image.open(png) as image:
            images.append(image.convert('RGB'))
        wanted.extend([('conversion', key, True), ('conversion', key, False),
                       ('frame', step, state['presentation'], point['pixels']['sha256'])])
    wanted.extend([('commit','Return',True), ('commit','Return',False)])
    actual = []
    for event in events:
        if event.get('stage') in ('conversion', 'commit') and 'keysym' in event:
            actual.append((event['stage'], event['keysym'], event['down']))
        if event.get('stage') == 'candidate-navigation':
            gpui.require(event['type'] == 'frame', 'unexpected navigation event')
            actual.append(('frame',event['step'],event['presentation'],event['sha256']))
    gpui.require(actual == wanted, 'candidate frame not captured between its key release and following press')
    gpui.require(len(set(previews[1:])) == 2, 'Up did not change the provisional candidate')
    final = base['committed']
    gpui.require(final['committed'] == previews[-1] and final['commits'] == 1
                 and final['presentation'] > previous, 'Return did not commit final provisional candidate once')
    committed = next(p for p in result['checkpoints'] if p['stage'] == 'committed')
    gpui.require(committed['pixels']['file'] == 'committed.png'
                 and gpui.sha(root/'committed.png') == committed['pixels']['sha256'],
                 'committed native frame artifact changed')
    with Image.open(root/'committed.png') as im:
        gpui.require(im.format == 'PNG' and im.size == (960,640), 'wrong committed PNG geometry')
        done = im.convert('RGB')
    # Reject identical/field-only frames: the intended review is of the popup,
    # not just Japanese text replacing itself inside the field. This is not OCR.
    field = tuple(result['focus_click']['field'])
    gpui.require(len(field) == 4 and 0 <= field[0] < field[2] <= 960
                 and 0 <= field[1] < field[3] <= 640, 'invalid admitted field bounds')
    def outside_field(left, right):
        diff = ImageChops.difference(left,right)
        ImageDraw.Draw(diff).rectangle(field, fill=(0,0,0))
        return sum(max(rgb)>16 for rgb in diff.getdata())
    gpui.require(outside_field(images[1],done)>100 and outside_field(images[2],done)>100
                 and outside_field(images[1],images[2])>100, 'candidate popup or changed highlight pixels absent')
    commits = re.findall(r'zwp_text_input_v1(?:#|@)\d+\.commit_string\(\d+, "([^"]*)"\)', log)
    gpui.require(commits == [final['committed']], 'native Wayland commit differs or is not unique')
    return {'status':'ready-for-manual-visual-review','candidate_table_verified':False,
            'committed_frame':committed['pixels'],
            'captures':[{**p['pixels'],'step':p['step'],'preview':p['observer']['preview']} for p in points],
            'verify_visually':'Space 2 and Up must visibly highlight different candidates matching the per-frame previews; Return must show the final text with the popup gone.'}


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('run',type=Path)
    args=parser.parse_args()
    try:
        print(json.dumps(verify(args.run),ensure_ascii=False,indent=2))
    except (gpui.evidence.EvidenceError, KeyError, ValueError, OSError, TypeError) as e:
        parser.exit(1,str(e)+'\n')


if __name__=='__main__':
    main()
