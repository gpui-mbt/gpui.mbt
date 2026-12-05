"""Replay one pinned upstream recording against a freshly run MoonBit adapter."""
import argparse
import hashlib
import json
import math
from pathlib import Path
import re
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / 'tests/conformance'
FAMILIES = ('bounds-intersects', 'bounds-join', 'bounds-contains', 'pixels-to-i32', 'app-entity', 'tab-stop', 'color-hex', 'util-rounding', 'keymap-context', 'keymap-bindings', 'platform-window', 'rgba-float', 'line-wrapper', 'line-wrap-assertions', 'subscription-set', 'elements-a11y', 'line-split', 'line-layout', 'color-background', 'key-dispatch', 'spring', 'a11y-tree', 'arena', 'bounds-tree', 'debug-overlay', 'entity-map', 'platform-atlas', 'profiler-window', 'gestures', 'observer-subscriptions', 'priority-queue', 'hang-incidents', 'paint-scene', 'randomized-tree', 'highlight-style', 'text-system', 'builder-helpers', 'journal-ring', 'svg-fonts', 'journal-writer', 'path-winding', 'core-identity', 'hang-boundaries', 'app-harness', 'core-lifecycle', 'profiler-properties', 'app-state', 'animation', 'window-touch', 'window-underline', 'window-atlas', 'list-query', 'image-fit', 'asset-cache', 'animation-timeline', 'app-events', 'frame-pacing', 'frame-loop', 'window-state', 'window-events')
TARGETS = ('js', 'native', 'wasm', 'wasm-gc')


def unique(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f'duplicate key: {key}')
        result[key] = value
    return result


def decode(raw):
    return json.loads(raw, object_pairs_hook=unique)


def bound(path, digest):
    raw = path.read_bytes()
    if hashlib.sha256(raw).hexdigest() != digest:
        raise ValueError(f'{path.name}: SHA-256 differs from recorded binding')
    return raw


def coordinates(value, count=4):
    return isinstance(value, list) and len(value) == count and all(
        type(n) in (int, float) and math.isfinite(n) for n in value)


def valid(family, value):
    if family == 'app-entity':
        if not isinstance(value, dict):
            return False
        if value.keys() == {'live'}:
            return type(value['live']) is bool
        return value.keys() == {'count'} and type(value['count']) is int
    if family == 'util-rounding':
        return type(value) in (int, float) and math.isfinite(value)
    if family == 'keymap-context':
        return isinstance(value, (str, bool))
    if family == 'key-dispatch':
        return (isinstance(value, dict) and bool(value) and all(
            type(item) is bool or (type(item) is int and item >= 0)
            for item in value.values()))
    if family == 'line-layout':
        if isinstance(value, list):
            return all(type(item) in (int, float) for item in value)
        return (isinstance(value, dict) and bool(value) and all(
            isinstance(item, (list, bool, int, float)) for item in value.values()))
    if family in ('paint-scene', 'randomized-tree', 'highlight-style', 'text-system', 'builder-helpers', 'journal-ring', 'svg-fonts', 'journal-writer', 'path-winding', 'core-identity', 'hang-boundaries', 'app-harness', 'core-lifecycle', 'profiler-properties', 'app-state', 'animation', 'window-touch', 'window-underline', 'window-atlas', 'list-query', 'image-fit', 'asset-cache', 'animation-timeline', 'app-events', 'frame-pacing', 'frame-loop', 'window-state', 'window-events'):
        return isinstance(value, dict) and bool(value)
    if family == 'paint-scene':
        return isinstance(value, dict) and bool(value)
    if family == 'hang-incidents':
        return isinstance(value, dict) and bool(value)
    if family in ('observer-subscriptions', 'priority-queue'):
        return (isinstance(value, dict) and bool(value) and all(
            type(item) is bool
            or (type(item) is int and item >= 0)
            or (isinstance(item, list) and all(type(part) is int for part in item))
            for item in value.values()))
    if family == 'gestures':
        return isinstance(value, dict) and bool(value)
    if family == 'profiler-window':
        return isinstance(value, dict) and bool(value)
    if family == 'platform-atlas':
        return (isinstance(value, dict) and bool(value) and all(
            type(item) is bool
            or (type(item) is int and item >= 0)
            for item in value.values()))
    if family == 'entity-map':
        return (isinstance(value, dict) and bool(value) and all(
            type(item) is bool
            or (type(item) is int and item >= 0)
            or (isinstance(item, list) and all(type(part) is int for part in item))
            for item in value.values()))
    if family == 'debug-overlay':
        def debug_value_ok(item):
            return (type(item) is bool
                    or (type(item) is str)
                    or (isinstance(item, list) and all(type(part) is str for part in item)))
        return (isinstance(value, dict) and bool(value)
                and all(debug_value_ok(item) for item in value.values()))
    if family == 'bounds-tree':
        return (isinstance(value, dict) and bool(value) and all(
            type(item) is bool
            or (type(item) is int and item >= 0)
            or (isinstance(item, list) and all(type(part) is int for part in item))
            for item in value.values()))
    if family == 'arena':
        return (isinstance(value, dict) and bool(value) and all(
            type(item) is bool
            or (type(item) is int and item >= 0)
            or (isinstance(item, list) and all(type(part) is int for part in item))
            for item in value.values()))
    if family == 'a11y-tree':
        return (isinstance(value, dict) and bool(value) and all(
            type(item) is bool or (type(item) is int and item >= 0)
            for item in value.values()))
    if family == 'spring':
        return (isinstance(value, dict) and bool(value)
                and all(type(item) is bool for item in value.values()))
    if family == 'line-split':
        return (isinstance(value, dict) and bool(value) and all(
            isinstance(item, (str, bool, int, float))
            or (isinstance(item, list)
                and all(isinstance(part, (str, bool, int, float)) for part in item))
            for item in value.values()))
    if family == 'elements-a11y':
        allowed = {'author_id', 'label', 'value', 'placeholder', 'numeric_value',
                   'min_numeric_value', 'max_numeric_value', 'numeric_value_step'}
        return (isinstance(value, dict) and value.keys() <= allowed
                and all(isinstance(item, (str, int, float)) for item in value.values()))
    if family == 'subscription-set':
        return (isinstance(value, dict)
                and value.keys() == {'visited', 'removed'}
                and isinstance(value['visited'], list)
                and isinstance(value['removed'], list)
                and all(type(item) is int for item in value['visited'])
                and all(type(item) is int for item in value['removed']))
    if family == 'line-wrap-assertions':
        if isinstance(value, dict):
            return (value.keys() == {'text', 'runs_sum', 'text_len'}
                    and isinstance(value['text'], str)
                    and type(value['runs_sum']) is int
                    and type(value['text_len']) is int)
        if isinstance(value, list) and value and all(
                isinstance(pair, list) and len(pair) == 2
                and all(type(item) is int for item in pair) for pair in value):
            return True
        return (isinstance(value, list) and all(
            isinstance(boundary, dict)
            and boundary.keys() == {'ix', 'next_indent'}
            and type(boundary['ix']) is int
            and type(boundary['next_indent']) is int
            for boundary in value))
    if family == 'line-wrapper':
        if isinstance(value, dict):
            return (value.keys() in ({'text', 'runs'}, {'text', 'runs', 'wrap_count'})
                    and isinstance(value['text'], str)
                    and isinstance(value['runs'], list)
                    and all(type(length) is int for length in value['runs'])
                    and (('wrap_count' not in value)
                         or type(value['wrap_count']) is int))
        return (isinstance(value, list) and all(
            isinstance(boundary, dict)
            and boundary.keys() == {'ix', 'next_indent'}
            and type(boundary['ix']) is int
            and type(boundary['next_indent']) is int
            for boundary in value))
    if family == 'color-background':
        def hsla_ok(item):
            return (isinstance(item, dict) and item.keys() == {'h', 's', 'l', 'a'}
                    and all(type(value) in (int, float) and math.isfinite(value)
                            for value in item.values()))
        def gradient_ok(item):
            return (isinstance(item, dict) and item.keys() == {'tag_ok', 'from', 'to',
                                                               'opacity_from', 'opacity_to',
                                                               'transparent', 'zero_transparent'}
                    and hsla_ok(item['from']) and hsla_ok(item['to'])
                    and hsla_ok(item['opacity_from']) and hsla_ok(item['opacity_to'])
                    and all(type(item[key]) is bool for key in
                            ('tag_ok', 'transparent', 'zero_transparent')))
        if gradient_ok(value):
            return True
        return (isinstance(value, dict)
                and value.keys() == {'solid', 'opacity', 'solid_transparent',
                                     'zero_transparent', 'transparent_background'}
                and hsla_ok(value['solid']) and hsla_ok(value['opacity'])
                and all(type(value[key]) is bool for key in
                        ('solid_transparent', 'zero_transparent', 'transparent_background')))
    if family == 'rgba-float':
        return (isinstance(value, dict)
                and value.keys() == {'red', 'green', 'blue', 'alpha'}
                and all(type(value[channel]) in (int, float)
                        and math.isfinite(value[channel]) for channel in value))
    if family == 'platform-window':
        if isinstance(value, dict) and value.keys() == {'error'}:
            return value['error'] == 'no-valid-buttons'
        if isinstance(value, dict) and value.keys() == {'left', 'right'}:
            return all(isinstance(value[side], list)
                       and all(isinstance(button, str) for button in value[side])
                       for side in ('left', 'right'))
        return value is None or (type(value) in (int, float) and math.isfinite(value))
    if family == 'keymap-bindings':
        return (isinstance(value, list) and all(
            isinstance(item, dict) and (
                (item.keys() == {'actions', 'pending'}
                 and isinstance(item['actions'], list)
                 and all(isinstance(action, str) for action in item['actions'])
                 and type(item['pending']) is bool)
                or (item.keys() == {'keystrokes'}
                    and isinstance(item['keystrokes'], list)
                    and all(isinstance(keys, str) for keys in item['keystrokes']))
                or (item.keys() == {'bindings'}
                    and isinstance(item['bindings'], list)
                    and all(isinstance(pair, list) and len(pair) == 2
                            and all(isinstance(part, str) for part in pair)
                            for pair in item['bindings'])))
            for item in value))
    if family == 'color-hex':
        return (isinstance(value, dict) and value.keys() == {'rgba'}
                and isinstance(value['rgba'], list) and len(value['rgba']) == 4
                and all(type(c) is int and 0 <= c <= 255 for c in value['rgba']))
    if family == 'tab-stop':
        if not isinstance(value, dict) or value.keys() != {
                'next', 'prev', 'overflow_next', 'overflow_prev', 'anchors'}:
            return False
        arrays = value['next'], value['prev']
        return (all(isinstance(a, list) and all(isinstance(s, str) for s in a) for a in arrays)
                and isinstance(value['overflow_next'], str)
                and isinstance(value['overflow_prev'], str)
                and isinstance(value['anchors'], dict)
                and all(isinstance(k, str) and isinstance(v, str)
                        for k, v in value['anchors'].items()))
    if family == 'pixels-to-i32':
        return type(value) in (int, float) and math.isfinite(value) and value == int(value)
    if family != 'bounds-join':
        return type(value) is bool
    return isinstance(value, dict) and value.keys() == {'join', 'union'} and all(
        coordinates(v) for v in value.values())


def assertion_oracle(data, family, manifest, value):
    required = {'kind', 'zed_revision', 'source_path', 'source_sha256', 'toolchain',
                'upstream_tests', 'upstream_tests_passed', 'upstream_tests_ran',
                'upstream_tests_sha256', 'provenance_sha256'}
    if value.keys() != required:
        raise ValueError('recording manifest lacks an assertion-oracle record')
    provenance_path = data / 'provenance' / f'{family}.json'
    if not provenance_path.is_file():
        raise ValueError(f'{provenance_path}: oracle provenance is not vendored')
    provenance = decode(provenance_path.read_bytes())
    provenance_required = {'kind', 'zed_revision', 'zed_clean', 'source_path', 'source_sha256',
                           'toolchain', 'upstream_tests', 'upstream_tests_passed',
                           'upstream_tests_ran', 'upstream_tests_failed',
                           'upstream_tests_sha256', 'cases_sha256', 'reference_sha256',
                           'limitation'}
    if provenance.keys() != provenance_required:
        raise ValueError('vendored assertion provenance has an unexpected schema')
    if hashlib.sha256(provenance_path.read_bytes()).hexdigest() != value['provenance_sha256']:
        raise ValueError('assertion provenance digest does not match the manifest')
    if (provenance['cases_sha256'] != manifest['cases_sha256']
            or provenance['reference_sha256'] != manifest['reference_sha256']):
        raise ValueError('assertion provenance does not bind this corpus')
    if provenance['zed_clean'] is not True or provenance['upstream_tests_passed'] is not True:
        raise ValueError('assertion provenance is not from a clean passing run')
    for key in required - {'provenance_sha256', 'toolchain'}:
        if value[key] != provenance[key]:
            raise ValueError(f'assertion oracle {key} disagrees with the vendored provenance')
    toolchain = provenance['toolchain']
    if (not isinstance(toolchain, dict)
            or toolchain.keys() != {'rustc', 'cargo', 'host', 'rustc_verbose'}
            or value['toolchain'] != {k: toolchain[k] for k in ('rustc', 'cargo', 'host')}):
        raise ValueError('assertion oracle toolchain disagrees with the vendored provenance')
    if value['zed_revision'] != manifest['source_revision']:
        raise ValueError('assertion oracle is not the pinned revision')
    declared = sorted(str(item).rsplit('::', 1)[-1] for item in manifest.get('upstream_tests', []))
    executed = sorted(str(item).rsplit('::', 1)[-1] for item in value['upstream_tests_ran'])
    if not declared or declared != executed:
        raise ValueError('manifest declarations and executed tests differ')
    canonical = '\n'.join(sorted(value['upstream_tests_ran'])) + (
        f"\n{len(value['upstream_tests_ran'])} passed; 0 failed")
    if value['upstream_tests_sha256'] != hashlib.sha256(canonical.encode()).hexdigest():
        raise ValueError('assertion test-outcome digest is inconsistent')
    return value


def oracle(data, family, manifest):
    value = manifest.get('oracle')
    if not isinstance(value, dict):
        raise ValueError('recording manifest lacks an oracle record')
    if value.get('kind') == 'gpui-test-assertions':
        return assertion_oracle(data, family, manifest, value)
    required = {'kind', 'zed_revision', 'gpui_features', 'toolchain', 'upstream_tests',
                'upstream_tests_passed', 'upstream_tests_ran', 'upstream_tests_sha256',
                'provenance_sha256', 'oracle_lock_sha256', 'zed_lock_sha256'}
    if not isinstance(value, dict) or value.keys() != required:
        raise ValueError('recording manifest lacks a full-build oracle record')
    provenance_path = data / 'provenance' / f'{family}.json'
    if not provenance_path.is_file():
        raise ValueError(f'{provenance_path}: oracle provenance is not vendored')
    provenance = decode(provenance_path.read_bytes())
    provenance_required = {'kind', 'zed_revision', 'zed_clean', 'gpui_crate', 'gpui_features',
                           'toolchain', 'command', 'upstream_tests', 'upstream_tests_passed',
                           'upstream_tests_ran', 'upstream_tests_failed',
                           'upstream_tests_sha256', 'oracle_lock_sha256', 'zed_lock_sha256',
                           'cases_sha256', 'reference_sha256'}
    if provenance.keys() != provenance_required:
        raise ValueError('vendored oracle provenance has an unexpected schema')
    if hashlib.sha256(provenance_path.read_bytes()).hexdigest() != value['provenance_sha256']:
        raise ValueError('oracle provenance digest does not match the manifest')
    if (provenance['cases_sha256'] != manifest['cases_sha256']
            or provenance['reference_sha256'] != manifest['reference_sha256']):
        raise ValueError('oracle provenance does not bind this corpus')
    if provenance['zed_clean'] is not True or provenance['gpui_crate'] != 'crates/gpui':
        raise ValueError('oracle did not record a clean gpui crate build')
    for key in ('kind', 'zed_revision', 'gpui_features', 'upstream_tests',
                'upstream_tests_passed', 'upstream_tests_ran', 'upstream_tests_sha256',
                'oracle_lock_sha256', 'zed_lock_sha256'):
        if value[key] != provenance[key]:
            raise ValueError(f'oracle {key} disagrees with the vendored provenance')
    toolchain = provenance['toolchain']
    if (not isinstance(toolchain, dict) or toolchain.keys() != {'rustc', 'cargo', 'host',
                                                               'rustc_verbose'}
            or not all(isinstance(toolchain[k], str) and toolchain[k] for k in toolchain)
            or not toolchain['rustc'].startswith('rustc ')):
        raise ValueError('oracle toolchain record is incomplete')
    if value['toolchain'] != {k: toolchain[k] for k in ('rustc', 'cargo', 'host')}:
        raise ValueError('oracle toolchain disagrees with the vendored provenance')
    if value['kind'] != 'gpui-crate' or value['zed_revision'] != manifest['source_revision']:
        raise ValueError('oracle is not the pinned GPUI crate build')
    if value['gpui_features'] != ['test-support'] or value['upstream_tests_passed'] is not True:
        raise ValueError('oracle did not build the pinned crate with passing tests')
    names = value['upstream_tests_ran']
    if (not isinstance(names, list) or not names
            or not all(isinstance(name, str) and name for name in names)):
        raise ValueError('oracle upstream test list is incomplete')
    canonical = '\n'.join(sorted(names)) + f'\n{len(names)} passed; 0 failed'
    if value['upstream_tests_sha256'] != hashlib.sha256(canonical.encode()).hexdigest():
        raise ValueError('oracle upstream test-outcome digest is inconsistent')
    if 'upstream_tests' in manifest:
        declared = sorted(str(item).rsplit('::', 1)[-1] for item in manifest['upstream_tests'])
        executed = sorted(str(item).rsplit('::', 1)[-1] for item in names)
        if declared != executed:
            raise ValueError('manifest declarations and executed tests differ')
    return value


def fixture(data, family):
    manifest = decode((data / f'{family}.json').read_bytes())
    if family in ('tab-stop', 'color-hex', 'util-rounding', 'keymap-context', 'keymap-bindings', 'platform-window', 'rgba-float', 'line-wrapper', 'line-wrap-assertions', 'subscription-set', 'elements-a11y', 'line-split', 'line-layout', 'color-background', 'key-dispatch', 'spring', 'a11y-tree', 'arena', 'bounds-tree', 'debug-overlay', 'entity-map', 'platform-atlas', 'profiler-window', 'gestures', 'observer-subscriptions', 'priority-queue', 'hang-incidents', 'paint-scene', 'randomized-tree', 'highlight-style', 'text-system', 'builder-helpers', 'journal-ring', 'svg-fonts', 'journal-writer', 'path-winding', 'core-identity', 'hang-boundaries', 'app-harness', 'core-lifecycle', 'profiler-properties', 'app-state', 'animation', 'window-touch', 'window-underline', 'window-atlas', 'list-query', 'image-fit', 'asset-cache', 'animation-timeline', 'app-events', 'frame-pacing', 'frame-loop', 'window-state', 'window-events'):
        required = {'source_revision', 'upstream_tests', 'cases_sha256',
                    'reference_sha256', 'oracle'}
    else:
        attribution = 'upstream_symbol' if family == 'bounds-contains' else 'upstream_test'
        required = {'source_revision', attribution, 'cases_sha256',
                    'reference_sha256', 'oracle'}
    if manifest.keys() != required:
        raise ValueError('invalid recording manifest')
    if not re.fullmatch('[0-9a-f]{40}', manifest['source_revision']):
        raise ValueError('invalid source revision')
    manifest['oracle'] = oracle(data, family, manifest)
    cases = decode(bound(data / (family.replace('-', '_') + '_cases.json'), manifest['cases_sha256']))
    if not isinstance(cases, list) or not cases:
        raise ValueError('empty or invalid case list')
    ids = []
    if family in ('paint-scene', 'randomized-tree', 'highlight-style', 'text-system', 'builder-helpers', 'journal-ring', 'svg-fonts', 'journal-writer', 'path-winding', 'core-identity', 'hang-boundaries', 'app-harness', 'core-lifecycle', 'profiler-properties', 'app-state', 'animation', 'window-touch', 'window-underline', 'window-atlas', 'list-query', 'image-fit', 'asset-cache', 'animation-timeline', 'app-events', 'frame-pacing', 'frame-loop', 'window-state', 'window-events'):
        for case in cases:
            if (not case.keys() >= {'id', 'upstream_test', 'op', 'expected'}
                    or not isinstance(case['id'], str) or not case['id']
                    or not isinstance(case['expected'], dict) or not case['expected']):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    elif family == 'paint-scene':
        for case in cases:
            if (not case.keys() >= {'id', 'upstream_test', 'op', 'expected'}
                    or not isinstance(case['id'], str) or not case['id']
                    or not isinstance(case['expected'], dict) or not case['expected']):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    elif family == 'hang-incidents':
        for case in cases:
            if (not case.keys() >= {'id', 'upstream_test', 'op', 'expected'}
                    or not isinstance(case['id'], str) or not case['id']
                    or not isinstance(case['expected'], dict) or not case['expected']):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    elif family in ('observer-subscriptions', 'priority-queue'):
        for case in cases:
            if (not case.keys() >= {'id', 'upstream_test', 'op', 'expected'}
                    or not isinstance(case['id'], str) or not case['id']
                    or not valid(family, case['expected'])):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    elif family == 'gestures':
        for case in cases:
            if (not case.keys() >= {'id', 'upstream_test', 'op', 'expected'}
                    or not isinstance(case['id'], str) or not case['id']
                    or not isinstance(case['expected'], dict) or not case['expected']):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    elif family == 'profiler-window':
        for case in cases:
            if (not case.keys() >= {'id', 'upstream_test', 'op', 'expected'}
                    or not isinstance(case['id'], str) or not case['id']
                    or not isinstance(case['expected'], dict) or not case['expected']):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    elif family == 'platform-atlas':
        for case in cases:
            if (not case.keys() >= {'id', 'upstream_test', 'op', 'expected'}
                    or not isinstance(case['id'], str) or not case['id']
                    or not valid('platform-atlas', case['expected'])):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    elif family == 'entity-map':
        for case in cases:
            if (not case.keys() >= {'id', 'upstream_test', 'op', 'expected'}
                    or not isinstance(case['id'], str) or not case['id']
                    or not valid('entity-map', case['expected'])):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    elif family == 'debug-overlay':
        for case in cases:
            if (not case.keys() >= {'id', 'upstream_test', 'op', 'expected'}
                    or not isinstance(case['id'], str) or not case['id']
                    or not valid('debug-overlay', case['expected'])):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    elif family == 'bounds-tree':
        for case in cases:
            if (not case.keys() >= {'id', 'upstream_test', 'op', 'expected'}
                    or not isinstance(case['id'], str) or not case['id']
                    or not valid('bounds-tree', case['expected'])):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    elif family == 'arena':
        for case in cases:
            if (not case.keys() >= {'id', 'upstream_test', 'op', 'expected'}
                    or not isinstance(case['id'], str) or not case['id']
                    or not valid('arena', case['expected'])):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    elif family == 'a11y-tree':
        for case in cases:
            if (not case.keys() >= {'id', 'upstream_test', 'op', 'expected'}
                    or not isinstance(case['id'], str) or not case['id']
                    or not valid('a11y-tree', case['expected'])):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    elif family == 'spring':
        for case in cases:
            if (not case.keys() >= {'id', 'upstream_test', 'op', 'expected'}
                    or not isinstance(case['id'], str) or not case['id']
                    or not valid('spring', case['expected'])):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    elif family == 'key-dispatch':
        for case in cases:
            if (not case.keys() >= {'id', 'upstream_test', 'op', 'expected'}
                    or not isinstance(case['id'], str) or not case['id']
                    or not valid('key-dispatch', case['expected'])):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    elif family == 'color-background':
        for case in cases:
            op = case.get('op', 'solid')
            ok_keys = case.keys() >= {'id', 'upstream_test', 'expected'}
            solid_ok = ('color' not in case
                        or (isinstance(case.get('color'), list) and len(case['color']) == 4))
            if (not ok_keys or not isinstance(case['id'], str) or not case['id']
                    or op not in ('solid', 'gradient') or not solid_ok
                    or not valid('color-background', case['expected'])):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    elif family == 'line-layout':
        for case in cases:
            if (not case.keys() >= {'id', 'upstream_test', 'op', 'expected'}
                    or not isinstance(case['id'], str) or not case['id']
                    or not valid('line-layout', case['expected'])):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    elif family == 'line-split':
        for case in cases:
            if (not case.keys() >= {'id', 'upstream_test', 'op', 'expected'}
                    or not isinstance(case['id'], str) or not case['id']
                    or not valid('line-split', case['expected'])):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    elif family == 'elements-a11y':
        for case in cases:
            if (not case.keys() >= {'id', 'upstream_test', 'op', 'expected'}
                    or not isinstance(case['id'], str) or not case['id']
                    or not valid('elements-a11y', case['expected'])):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    elif family == 'subscription-set':
        for case in cases:
            if (not case.keys() >= {'id', 'upstream_test', 'op', 'expected'}
                    or not isinstance(case['id'], str) or not case['id']
                    or not valid('subscription-set', case['expected'])):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    elif family == 'line-wrap-assertions':
        for case in cases:
            if (not case.keys() >= {'id', 'upstream_test', 'op', 'expected'}
                    or not isinstance(case['id'], str) or not case['id']
                    or not isinstance(case['expected'], (list, dict))):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    elif family == 'line-wrapper':
        for case in cases:
            common = {'id', 'upstream_test', 'op', 'width', 'expected'}
            if (not isinstance(case.get('id'), str) or not case['id']
                    or not common <= case.keys()
                    or not valid('line-wrapper', case['expected'])):
                raise ValueError(f'invalid case: {case}')
            if case['op'] == 'wrap':
                if (not case.keys() >= {'fragments', 'indent'}
                        or not isinstance(case['fragments'], list)
                        or not isinstance(case['indent'], str)):
                    raise ValueError(f'invalid wrap case: {case}')
            elif case['op'] in ('truncate', 'truncate_wrapped'):
                required = {'text', 'affix', 'runs', 'from'}
                if case['op'] == 'truncate_wrapped':
                    required.add('max_lines')
                if (not case.keys() >= required
                        or not isinstance(case['text'], str)
                        or not isinstance(case['affix'], str)
                        or not isinstance(case['runs'], list)
                        or case['from'] not in ('start', 'end', 'middle')):
                    raise ValueError(f'invalid truncation case: {case}')
            else:
                raise ValueError(f'unknown line wrapper op: {case}')
            ids.append(case['id'])
    elif family == 'rgba-float':
        for case in cases:
            if (not case.keys() >= {'id', 'upstream_test', 'op', 'color', 'value', 'expected'}
                    or not isinstance(case['id'], str) or not case['id']
                    or case['op'] not in ('alpha', 'opacity')
                    or not isinstance(case['color'], list) or len(case['color']) != 4):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    elif family == 'platform-window':
        for case in cases:
            if (not case.keys() >= {'id', 'upstream_test', 'op', 'expected'}
                    or not isinstance(case['id'], str) or not case['id']
                    or case['op'] not in ('parse', 'linux_default', 'refresh', 'refresh_invalid')):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    elif family == 'keymap-bindings':
        for case in cases:
            if (not case.keys() >= {'id', 'upstream_test', 'bindings', 'queries'}
                    or not isinstance(case['id'], str) or not case['id']
                    or not isinstance(case['bindings'], list)
                    or not isinstance(case['queries'], list)):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    elif family == 'keymap-context':
        for case in cases:
            if (not case.keys() >= {'id', 'upstream_test', 'op', 'expected'}
                    or not isinstance(case['id'], str) or not case['id']
                    or case['op'] not in ('parse_predicate', 'parse_context', 'eval', 'superset')
                    or not isinstance(case['expected'], (str, bool))):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    elif family == 'util-rounding':
        for case in cases:
            if (case.keys() != {'id', 'upstream_test', 'op', 'value', 'scale', 'expected'}
                    or not isinstance(case['id'], str) or not case['id']
                    or case['op'] not in ('half', 'round', 'stroke', 'floor', 'ceil')
                    or type(case['value']) not in (int, float)
                    or type(case['scale']) not in (int, float)
                    or type(case['expected']) not in (int, float)):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    elif family == 'color-hex':
        for case in cases:
            if (case.keys() != {'id', 'upstream_test', 'hex'}
                    or not isinstance(case['id'], str) or not case['id']
                    or not isinstance(case['upstream_test'], str)
                    or not isinstance(case['hex'], str)):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    elif family == 'tab-stop':
        for case in cases:
            if (not case.keys() >= {'id', 'upstream_test', 'ops', 'expected', 'anchors'}
                    or not isinstance(case['id'], str) or not case['id']
                    or not isinstance(case['ops'], list)
                    or not all(isinstance(op, str) for op in case['ops'])
                    or not isinstance(case['anchors'], list)
                    or not all(isinstance(k, str) for k in case['anchors'])):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    elif family == 'app-entity':
        for case in cases:
            if (case.keys() != {'id', 'op'} or not isinstance(case['id'], str)
                    or case['op'] not in ('create', 'read', 'update')):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    elif family == 'pixels-to-i32':
        tokens = {'12.9', '-12.9', 'f32::MAX', 'f32::MIN', 'INFINITY', 'NEG_INFINITY', 'NAN'}
        for case in cases:
            if (case.keys() != {'id', 'token'} or case['id'] not in tokens
                    or case['token'] != case['id']):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    else:
        other, count = ('point', 2) if family == 'bounds-contains' else ('b', 4)
        for case in cases:
            if (case.keys() != {'id', 'a', other} or not isinstance(case['id'], str)
                    or not case['id'] or not coordinates(case['a']) or not coordinates(case[other], count)):
                raise ValueError(f'invalid case: {case}')
            ids.append(case['id'])
    if len(set(ids)) != len(ids):
        raise ValueError('duplicate input id')
    expected = {}
    for line in bound(data / f'{family}-reference.ndjson', manifest['reference_sha256']).splitlines():
        row = decode(line)
        key = row.pop('id')
        field = 'i32' if family == 'pixels-to-i32' else family.removeprefix('bounds-')
        if family in ('util-rounding', 'keymap-context', 'keymap-bindings', 'platform-window', 'rgba-float', 'line-wrapper', 'line-wrap-assertions', 'subscription-set', 'elements-a11y', 'line-split', 'line-layout', 'color-background', 'key-dispatch', 'spring', 'a11y-tree', 'arena', 'bounds-tree', 'debug-overlay', 'entity-map', 'platform-atlas', 'profiler-window', 'gestures', 'observer-subscriptions', 'priority-queue', 'hang-incidents', 'paint-scene', 'randomized-tree', 'highlight-style', 'text-system', 'builder-helpers', 'journal-ring', 'svg-fonts', 'journal-writer', 'path-winding', 'core-identity', 'hang-boundaries', 'app-harness', 'core-lifecycle', 'profiler-properties', 'app-state', 'animation', 'window-touch', 'window-underline', 'window-atlas', 'list-query', 'image-fit', 'asset-cache', 'animation-timeline', 'app-events', 'frame-pacing', 'frame-loop', 'window-state', 'window-events'):
            value = row['value']
        else:
            value = row[field] if family not in ('bounds-join', 'tab-stop', 'color-hex') and row.keys() == {field} else row
        if key in expected or not valid(family, value):
            raise ValueError(f'duplicate or malformed reference: {key}')
        expected[key] = value
    if list(expected) != ids:
        raise ValueError('reference/input id or order drift')
    return manifest, cases, expected


def compare(family, expected, actual):
    if not isinstance(actual, dict):
        raise ValueError('candidate must return an observation map')
    return [{'id': key, 'expected': expected.get(key), 'actual': actual.get(key),
             'match': key in expected and valid(family, actual.get(key)) and expected[key] == actual[key]}
            for key in dict.fromkeys([*expected, *actual])]


def normalize_case(case):
    normalized = dict(case)
    normalized.setdefault('op', 'solid')
    return normalized


def preserve(previous, cases, expected):
    _, old_cases, old_expected = previous
    current = {case['id']: case for case in cases}
    for old in old_cases:
        key = old['id']
        if (normalize_case(current.get(key, {})) != normalize_case(old)
                or expected.get(key) != old_expected[key]):
            raise ValueError(f'prior passing case removed or changed: {key}')


def check_base(revision, family, cases, expected):
    path = 'tests/conformance/'
    tracked = command('git', 'ls-tree', '--name-only', revision, path + family + '.json')
    if not tracked:  # First introduction of this family.
        return
    with tempfile.TemporaryDirectory() as tmp:
        data = Path(tmp)
        names = (family + '.json', family + '-reference.ndjson',
                 family.replace('-', '_') + '_cases.json', 'provenance/' + family + '.json')
        for name in names:
            (data / name).parent.mkdir(parents=True, exist_ok=True)
            (data / name).write_bytes(subprocess.check_output(['git', 'show', f'{revision}:{path}{name}'], cwd=ROOT))
        preserve(fixture(data, family), cases, expected)


def command(*args):
    return subprocess.check_output(args, cwd=ROOT, text=True).strip()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--target', choices=TARGETS, required=True)
    parser.add_argument('--family', choices=FAMILIES, default=FAMILIES[0])
    parser.add_argument('--report', type=Path, required=True)
    parser.add_argument('--baseline-ref', help='candidate base commit whose passing cases must be preserved')
    args = parser.parse_args()
    report = {'family': args.family, 'target': args.target, 'passed': False, 'results': []}
    try:
        report.update(candidate_revision=command('git', 'rev-parse', 'HEAD'),
                      candidate_dirty=bool(command('git', 'status', '--porcelain')),
                      toolchain=command('moon', 'version', '--all'))
        manifest, cases, expected = fixture(DATA, args.family)
        report.update(manifest)
        if args.baseline_ref:
            report['baseline_revision'] = command('git', 'rev-parse', '--verify', args.baseline_ref + '^{commit}')
            check_base(report['baseline_revision'], args.family, cases, expected)
        result = subprocess.run(['moon', 'run', 'examples/portable_conformance', '--target', args.target,
                                 '--', args.family, json.dumps(cases, separators=(',', ':'))],
                                cwd=ROOT, stdout=subprocess.PIPE, check=True)
        rows = compare(args.family, expected, decode(result.stdout))
        report.update(results=rows, passed=all(r['match'] for r in rows))
    except (ValueError, AttributeError, TypeError, KeyError, OSError, subprocess.SubprocessError) as exc:
        report['error'] = str(exc)
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps(report, indent=2) + '\n')
    print(f'{args.target}/{args.family}: {sum(r["match"] for r in report["results"])}/{len(report["results"])} matched ({args.report})')
    if 'error' in report:
        print(report['error'], file=sys.stderr)
    return 0 if report['passed'] else 1


if __name__ == '__main__':
    sys.exit(main())
