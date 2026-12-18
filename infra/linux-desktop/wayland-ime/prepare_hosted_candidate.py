#!/usr/bin/python3
"""Prepare a review candidate only; never launch the GUI, services or IPC.

This emits a small candidate and a receipt, not an executable-stage approval or
a portable runtime archive. The next stage must re-create and review the full
runtime closure on an isolated runner; do not execute merely because this passes.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import hosted_execution_inventory
from urllib.parse import urlsplit

HERE = 'infra/linux-desktop'
CONTAINER = 'debian:13@sha256:4c25275446ca371766b8b093c696782eabce06263fccacb8d5d813b3dc44b308'
DEBIAN_SNAPSHOT = '20261028T000000Z'


def run(argv, cwd, *, env=None, capture=False):
    return subprocess.run([str(x) for x in argv], cwd=cwd, env=env, check=True,
                          capture_output=capture, text=True, timeout=900).stdout


def sha(p):
    with p.open('rb') as f:
        return hashlib.file_digest(f, 'sha256').hexdigest()


def fetch(record):
    dest, url, expected, exact_size, cap = record
    if not url.startswith(('https://deb.debian.org/debian/pool/', 'https://cli.moonbitlang.com/')):
        raise RuntimeError('unrecognized public package origin')
    urls = [url]
    if url.startswith('https://deb.debian.org/debian/pool/'):
        for timestamp in (DEBIAN_SNAPSHOT, '20261006T000000Z'):
            urls.append(f'https://snapshot.debian.org/archive/debian/{timestamp}'
                        + urlsplit(url).path.removeprefix('/debian'))
    for candidate in urls:
        cmd = ['curl', '-fsSL', '--proto', '=https', '--proto-redir', '=https',
               '--connect-timeout', '15', '--max-time', '150', '--max-filesize', str(cap),
               '-o', str(dest), candidate]
        result = subprocess.run(cmd, capture_output=True, timeout=160)
        if (result.returncode == 0 and sha(dest) == expected
                and (exact_size is None or dest.stat().st_size == exact_size)):
            return
        dest.unlink(missing_ok=True)
    raise RuntimeError(f'could not obtain pinned archive {dest.name}')


def prepare(source, root, out):
    profile_lock = source / HERE / 'profile.hosted-ci.lock.json'
    mozc_lock = source / HERE / 'mozc-prefix/build.lock.json'
    profile = json.loads(profile_lock.read_text())
    mozc = json.loads(mozc_lock.read_text())
    cache = root / 'archives'
    cache.mkdir()
    p = lambda r, file: (cache / r[file], r['url'], r['sha256'], r.get('size'),
                          r.get('size', 150_000_000))
    recs = [p(r, 'archive') for r in profile['packages'] + profile['toolchain']['archives']]
    recs += [p(r, 'filename') for r in mozc['sources']]
    recs += [(cache / Path(r['Filename']).name, 'https://deb.debian.org/debian/' + r['Filename'],
              r['SHA256'], int(r['Size']), int(r['Size'])) for r in mozc['extra_build_packages']]
    unique = {}
    for row in recs:
        if row[0] in unique and unique[row[0]][2:4] != row[2:4]:
            raise RuntimeError(f'conflicting archive identity {row[0].name}')
        unique.setdefault(row[0], row)
    recs = list(unique.values())
    with ThreadPoolExecutor(max_workers=6) as pool:
        list(pool.map(fetch,recs))
    env = {'PATH': '/usr/bin:/bin', 'HOME': str(root), 'LC_ALL': 'C.UTF-8',
           'PYTHONDONTWRITEBYTECODE': '1'}
    desktop = [sys.executable, source/HERE/'gpui-desktop.py', '--root', root/'profile']
    desktop.extend(['--profile-variant','hosted-ci'])
    run(desktop + ['bootstrap', '--cache', cache, '--offline'], source, env=env)
    hosted_execution_inventory.preflight_system_runtime(root)
    prefix = root/'profile/prefix'
    run([sys.executable, source/HERE/'mozc-prefix/rebuild.py', '--sdk-root', prefix,
         '--runtime-prefix', prefix, '--build-root', root/'mozc-build',
         '--cache', cache, '--offline'], source, env=env)
    build_root=root/'app-build'
    manifest=build_root/'field-build.json'
    run(desktop+['build','--repo',source,'--output-dir',build_root,'--manifest-output',manifest],source,env=env)
    run([sys.executable, '-c',
         'import build_manifest,sys; x=build_manifest.verify_build_manifest(sys.argv[1]); '
         'assert x["mode"]=="built" and x["source_consistent"] is True',
         manifest],source/HERE,env=env)
    receipt=dict(status='prepared-hosted-v2-unqualified',native_status='NOT_RUN',
                 approved_for_execution=False,exact_restore_root=str(root),
                 field_build_sha256=sha(manifest),
                 mozc_build_sha256=sha(root/'mozc-build/build-result.json'),
                 profile_lock_sha256=sha(profile_lock),
                 official_archives={row[0].name:row[2] for row in recs},
                 container=CONTAINER, apt_snapshot=DEBIAN_SNAPSHOT,
                 source_commit=json.loads(manifest.read_text())['source']['head'])
    for name in ('test_candidate_navigation.py','test_gpui_probe.py'):
        run([sys.executable, source/HERE/'wayland-ime'/name],source,env=env)
    hosted_execution_inventory.collect(root,manifest,root/'mozc-build/build-result.json',out)
    receipt['execution_inventory_sha256']=sha(out/'execution-inventory.json')
    sample=root/hosted_execution_inventory.APP
    receipt['app_sha256']=sha(sample)
    receipt['engine_sha256']=sha(root/hosted_execution_inventory.ENGINE)
    receipt['component_sha256']=sha(root/hosted_execution_inventory.COMP)
    shutil.copyfile(sample,out/'linux_text_field.elf')
    (out/'prepare-receipt.json').write_text(json.dumps(receipt,indent=2)+'\n')
    return

if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--source', required=True, type=Path)
    p.add_argument('--out', required=True, type=Path)
    p.add_argument('--hosted-v2', action='store_true', required=True)
    a=p.parse_args()
    runner=Path('/__w/_temp')
    anchor=runner/'gpui-ime-owned'
    source=anchor/'source'
    out=runner/'ime-candidate-output'
    root=anchor/'closure'
    if (a.source.resolve()!=source or a.out.resolve()!=out or any(out.iterdir())
            or os.environ.get('RUNNER_TEMP')!=str(runner)
            or anchor.resolve()!=anchor or anchor.stat().st_uid!=os.geteuid()
            or anchor.stat().st_mode & 0o077):
        p.error('hosted preparation requires the fixed, freshly-owned runner anchor')
    root.mkdir(mode=0o700)
    prepare(source,root,out)
