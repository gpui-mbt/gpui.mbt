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
import shlex
import shutil
import subprocess
import sys
import tarfile
import tempfile
from urllib.parse import urlsplit

HERE = 'infra/linux-desktop'
SDK = [
    ('sdk.tar.gz', 'https://cli.moonbitlang.com/binaries/1.0.0-rc1%2B3c0520448/moonbit-linux-x86_64.tar.gz',
     '113527a9037fe12e463e6ac1e7698116bf703730243096328e4ac7e2774307c0', 180_000_000),
    ('core.tar.gz', 'https://cli.moonbitlang.com/cores/core-1.0.0-rc1%2B3c0520448.tar.gz',
     'a3f7d82f1195e28ad9aad7b9b8b4cbca490cbf8146b306a376ea3beba4173751', 30_000_000),
]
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
    profile_lock = source / HERE / 'profile.lock.json'
    mozc_lock = source / HERE / 'mozc-prefix/build.lock.json'
    profile = json.loads(profile_lock.read_text())
    mozc = json.loads(mozc_lock.read_text())
    cache = root / 'archives'
    cache.mkdir()
    moon = root / 'ci-moon'
    moon.mkdir()
    p = lambda r, file: (cache / r[file], r['url'], r['sha256'], r.get('size'),
                          r.get('size', 150_000_000))
    recs = [p(r, 'archive') for r in profile['packages'] + profile['toolchain']['archives']]
    recs += [p(r, 'filename') for r in mozc['sources']]
    recs += [(cache / Path(r['Filename']).name, 'https://deb.debian.org/debian/' + r['Filename'],
              r['SHA256'], int(r['Size']), int(r['Size'])) for r in mozc['extra_build_packages']]
    recs += [(cache / name, url, digest, None, cap) for name, url, digest, cap in SDK]
    unique = {}
    for row in recs:
        if row[0] in unique and unique[row[0]][2:4] != row[2:4]:
            raise RuntimeError(f'conflicting archive identity {row[0].name}')
        unique.setdefault(row[0], row)
    recs = list(unique.values())
    with ThreadPoolExecutor(max_workers=6) as pool:
        list(pool.map(fetch, recs))
    env = {'PATH': '/usr/bin:/bin', 'HOME': str(root), 'LC_ALL': 'C.UTF-8',
           'PYTHONDONTWRITEBYTECODE': '1'}
    desktop = [sys.executable, source/HERE/'gpui-desktop.py', '--root', root/'profile']
    run(desktop + ['bootstrap', '--cache', cache, '--offline'], source, env=env)
    prefix = root/'profile/prefix'
    run([sys.executable, source/HERE/'mozc-prefix/rebuild.py', '--sdk-root', prefix,
         '--runtime-prefix', prefix, '--build-root', root/'mozc-build',
         '--cache', cache, '--offline'], source, env=env)
    with tarfile.open(cache/SDK[0][0]) as tar:
        tar.extractall(moon, filter='data')
    with tarfile.open(cache/SDK[1][0]) as tar:
        tar.extractall(moon/'lib', filter='data')
    for rel in ('bin/moon', 'bin/moonc', 'bin/moonrun', 'bin/internal/tcc'):
        (moon/rel).chmod(0o700)
    # Consume only the repo helper's quoted environment exports; no shell eval.
    exports = run(desktop+['env'], source, env=env, capture=True)
    for line in exports.splitlines():
        words = shlex.split(line)
        if words == ['unset', 'PKG_CONFIG_PATH']:
            env.pop('PKG_CONFIG_PATH', None)
            continue
        if len(words) != 2 or words[0] != 'export' or '=' not in words[1]:
            raise RuntimeError('unexpected SDK environment line')
        key, value = words[1].split('=', 1)
        env[key] = value
    env.update(MOON_HOME=str(moon), PATH=str(moon/'bin')+':'+env['PATH'])
    version = run([moon/'bin/moonc', '-v'], source, env=env, capture=True).strip()
    if 'v1.0.0-rc1+3c0520448' not in version:
        raise RuntimeError('CI MoonBit version mismatch')
    run([moon/'bin/moon', '-C', moon/'lib/core', 'bundle', '--warn-list', '-a', '--all'], source, env=env)
    run(['sh', 'scripts/prepare_ubuntu.sh'], source, env=env)
    run([moon/'bin/moon', 'build', 'examples/linux_text_field', '--target', 'native',
         '--target-dir', root/'build'], source, env=env)
    for name in ('test_candidate_navigation.py', 'test_gpui_probe.py'):
        run([sys.executable, source/HERE/'wayland-ime'/name], source, env=env)
    candidate = root/'build/native/debug/build/examples/linux_text_field/linux_text_field.exe'
    engine = root/'mozc-build/artifacts/ibus-engine-mozc'
    ref = lambda rev: run(['git', 'rev-parse', rev], source, env=env, capture=True).strip()
    if run(['git','status','--porcelain'], source, env=env, capture=True):
        raise RuntimeError('source closure changed during prepare')
    # Publish only known public source-derived bytes and a path-free receipt;
    # no raw logs, user environment, sockets, home or text-entry evidence.
    shutil.copyfile(candidate, out/'linux_text_field.elf')
    receipt = dict(source_commit=ref('HEAD'), source_tree=ref('HEAD^{tree}'), container=CONTAINER,
                   apt_snapshot=DEBIAN_SNAPSHOT, moonc_version=version,
                   sdk_files={rel: sha(moon/rel) for rel in ('bin/moon','bin/moonc','bin/moonrun','bin/internal/tcc')},
                   archives={row[0].name:row[2] for row in recs}, profile_lock=sha(profile_lock),
                   mozc_lock=sha(mozc_lock), app_sha256=sha(candidate), engine_sha256=sha(engine),
                   base_packages=run(['dpkg-query','-W','-f=${Package}=${Version}\\n'],source,env=env,capture=True).splitlines(),
                   native_executed=False, runtime_closure_reviewed=False, candidate_table_verified=False)
    (out/'prepare-receipt.json').write_text(json.dumps(receipt, indent=2, sort_keys=True)+'\n')


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--source', required=True, type=Path)
    p.add_argument('--out', required=True, type=Path)
    a = p.parse_args()
    if any(a.out.iterdir()) or a.source.resolve() in a.out.resolve().parents:
        raise SystemExit('output must be a fresh external directory')
    with tempfile.TemporaryDirectory(prefix='ime-candidate-', dir='/tmp') as temporary:
        prepare(a.source.resolve(), Path(temporary), a.out.resolve())
