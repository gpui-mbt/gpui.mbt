"""Prepare-only hosted byte inventory. No candidate entry point or IPC runs."""
import hashlib
import json
import os
from pathlib import Path
import re
import stat
import subprocess

TRIPLET = 'x86_64-linux-gnu'
LOADER = Path('/lib64/ld-linux-x86-64.so.2')
HOST_ANCHORS = tuple(Path(p) for p in ('/usr/lib','/usr/share','/usr/bin'))
APP = 'app-build/native/debug/build/examples/linux_text_field/linux_text_field.exe'
ENGINE = 'mozc-build/artifacts/ibus-engine-mozc'
COMP = 'mozc-build/artifacts/mozc.xml'
SYSTEM_ENV = {'PATH':'/usr/bin:/bin', 'LC_ALL':'C', 'HOME':'/nonexistent'}
MAP_LINE = re.compile(r'\s*(?:([^\s]+) => )?(/[^\s]+) \(0x[0-9a-fA-F]+\)\s*')
VDSO_LINE = re.compile(r'\s*linux-vdso\.so\.1 \(0x[0-9a-fA-F]+\)\s*')


def need(ok, msg):
    if not ok:
        raise RuntimeError(msg)


def digest(p):
    with p.open('rb') as f:
        return hashlib.file_digest(f,'sha256').hexdigest()


def invoke(args, *, env=SYSTEM_ENV, optional=False):
    result = subprocess.run(args,env=env,text=True,capture_output=True,timeout=20)
    if not optional:
        need(result.returncode == 0 and not result.stderr.strip(),
             f'provenance command failed: {Path(args[0]).name}; return={result.returncode}; {result.stderr.strip()[:400]}')
    return result


def under(p, base):
    return p==base or base in p.parents


def resolved_host(path):
    p=path.resolve(strict=True)
    need(any(under(p,base) for base in HOST_ANCHORS) and p.is_file(),'unexpected host file path: '+str(path))
    return p


def build_tree(root, names):
    for rel in names:
        d=root/rel
        need(d.is_dir() and not d.is_symlink(),'invalid explicit runtime directory '+rel)
    raw=[]
    for rel in names:
        scope=root/rel
        raw.extend([scope,*scope.rglob('*')])
    return sorted(set(raw),key=lambda p:p.relative_to(root).as_posix())


def parse_loader(text):
    result=[]
    for line in text.splitlines():
        if VDSO_LINE.fullmatch(line) or not line.strip():
            continue
        m=MAP_LINE.fullmatch(line)
        need(m is not None,'unresolved or unsupported dynamic loader diagnostic: '+line[:200])
        result.append((m[1] or Path(m[2]).name,Path(m[2])))
    need(result,'empty dynamic loader mapping')
    return result


def verify_elf(path, root):
    out=invoke(['/usr/bin/readelf','-W','-l','-d',str(path)]).stdout
    interpreters=re.findall(r'Requesting program interpreter: ([^]]+)',out)
    need(not interpreters or interpreters==[str(LOADER)],'unexpected PT_INTERP')
    need(not re.search(r'\((?:AUDIT|DEPAUDIT|FILTER|AUXILIARY)\)',out),
         'unsupported audit/filter dynamic tag')
    for rule in re.findall(r'\((?:RPATH|RUNPATH)\).*?\[(.*?)\]',out):
        for entry in rule.split(':'):
            if entry=='$ORIGIN':
                continue
            path_value=Path(entry)
            allowed_system=Path('/usr/lib')/TRIPLET/'weston'
            need(path_value==allowed_system,'unreviewed RPATH/RUNPATH in '+path.name)
    return interpreters


def detect_image_coder(name):
    matches=sorted((Path('/usr/lib')/TRIPLET).glob('ImageMagick-*/modules-*/coders/'+name+'.so'))
    need(len(matches)==1,'missing or ambiguous reviewed ImageMagick coder: '+name)
    return matches[0]


def roles(root):
    prefix=root/'profile/prefix'
    prlib=prefix/'usr/lib'/TRIPLET
    declared={
        'gpui':root/APP,
        'mozc-engine':root/ENGINE,
        'mozc-server':prefix/'usr/lib/mozc/mozc_server',
        'xvfb':prefix/'usr/bin/Xvfb',
        'weston':prefix/'usr/bin/weston',
        'weston-desktop-shell-client':prefix/'usr/libexec/weston-desktop-shell',
        'weston-x11':prlib/'libweston-14/x11-backend.so',
        'weston-desktop-shell-plugin':prlib/'weston/desktop-shell.so',
        'ibus':prefix/'usr/bin/ibus-daemon',
        'ibus-ui':prefix/'usr/libexec/ibus-ui-gtk3',
        'ibus-config':prefix/'usr/libexec/ibus-dconf',
        'ibus-gtk3-plugin':prlib/'gtk-3.0/3.0.0/immodules/im-ibus.so',
        'schema-compiler':prlib/'glib-2.0/glib-compile-schemas',
        'dbus':Path('/usr/bin/dbus-daemon'),
        'python':Path('/usr/bin/python3'),
        'python-xtest-dynamic':Path('/usr/lib')/TRIPLET/'libXtst.so.6',
        'python-x11-dynamic':Path('/usr/lib')/TRIPLET/'libX11.so.6',
        'convert':Path('/usr/bin/convert'),
        'imagemagick-xwd-coder':detect_image_coder('xwd'),
        'imagemagick-png-coder':detect_image_coder('png'),
    }
    return declared


def preflight_system_runtime(root):
    """Dependency-list probe before app/engine builds; report all failed roles."""
    prlib=root/'profile/prefix/usr/lib'/TRIPLET
    env=dict(SYSTEM_ENV,LD_LIBRARY_PATH=f'{prlib}:{prlib}/weston')
    faults=[]
    for name,path in roles(root).items():
        if name in ('gpui','mozc-engine'):
            continue  # those binaries do not exist yet; the final gate includes both
        try:
            target=path.resolve(strict=True)
            need(under(target,root) or any(under(target,d) for d in HOST_ANCHORS),
                 'unexpected runtime target')
            verify_elf(path,root)
            parse_loader(invoke([str(LOADER),'--list',str(path)],env=env).stdout)
        except (RuntimeError,OSError) as exc:
            faults.append(name+': '+str(exc))
    need(not faults,'prepare dependency preflight (nothing started):\n'+'\n'.join(faults))


def collect(root, field, mozc, out):
    prefix=root/'profile/prefix'
    prlib=prefix/'usr/lib'/TRIPLET
    env=dict(SYSTEM_ENV, LD_LIBRARY_PATH=f'{prlib}:{prlib}/weston')
    pkg_rows=invoke(['/usr/bin/dpkg-query','-W','-f=${binary:Package}\\t${Version}\\t${db:Status-Abbrev}\\n']).stdout.splitlines()
    packages={}
    for row in pkg_rows:
        package,version,status=row.split('\t')
        if status.startswith('ii'):
            need(package not in packages,'duplicate installed package')
            packages[package]=version
    need(packages,'no installed host package inventory')
    pkg_alias={key.split(':',1)[0]:key for key in sorted(packages)}
    owners={}
    external={}
    def hosted_file(path):
        resolved=resolved_host(path)
        key=str(resolved)
        if key in owners:
            return key
        candidates={str(path),key}
        if key.startswith('/usr/lib/'):
            candidates.add(key.removeprefix('/usr'))
        found=set()
        for item in sorted(candidates):
            query=invoke(['/usr/bin/dpkg-query','-S','--',item],optional=True)
            if query.returncode==0:
                for line in query.stdout.splitlines():
                    marker,sep,name=line.partition(': ')
                    if sep and name==item:
                        found.update(k if k in packages else pkg_alias.get(k) for k in marker.split(', '))
        found.discard(None)
        need(found,'no installed Debian owner for '+key)
        owners[key]={'sha256':digest(resolved),'size':resolved.stat().st_size,
                     'packages':{p:packages[p] for p in sorted(found)}}
        return key

    # Every runtime prefix/config byte is hashed, including declared plugin trees.
    # Build-only compiler/core and historical receipts remain separately attested.
    rows=[]
    for p in build_tree(root,('profile/prefix','profile/config'))+[root/APP,root/ENGINE,root/COMP]:
        rel=p.relative_to(root).as_posix();st=p.lstat()
        row={'name':rel,'mode':stat.S_IMODE(st.st_mode)}
        if stat.S_ISLNK(st.st_mode):
            target=p.resolve(strict=False)
            row.update(type='symlink',target=os.readlink(p))
            if not under(target,root):
                external[rel]=hosted_file(target)
        elif stat.S_ISDIR(st.st_mode):
            row.update(type='directory')
        elif stat.S_ISREG(st.st_mode):
            row.update(type='file',sha256=digest(p),size=st.st_size)
        else:
            raise RuntimeError('unsupported runtime path type: '+rel)
        rows.append(row)
    def role(path):
        target=path.resolve(strict=True)
        if under(target,root):
            need(target.is_file(),'missing runtime file')
            return {'runtime':target.relative_to(root).as_posix(),'sha256':digest(target)}
        return {'host':hosted_file(path)}
    loader=hosted_file(LOADER)
    declared=roles(root)
    links={}
    for name,path in declared.items():
        path_id=role(path)
        verify_elf(path,root)
        # glibc --list resolves the mappings without running a target executable.
        listing=invoke([str(LOADER),'--list',str(path)],env=env).stdout
        mappings=[]
        for soname,obj in parse_loader(listing):
            verify_elf(obj,root)
            mappings.append({'soname':soname,**role(obj)})
        links[name]={'file':path_id,'mappings':sorted(mappings,key=lambda x:x['soname'])}
    manifest=json.loads(field.read_text())
    build=json.loads(mozc.read_text())
    need(manifest.get('mode')=='built' and manifest.get('source_consistent') is True
         and manifest['binary']['sha256']==digest(root/APP) and build['engine_sha256']==digest(root/ENGINE)
         and build['native_conversion_tested'] is False,'build proofs do not bind actual runtime bytes')
    inventory_bytes=json.dumps(rows,sort_keys=True,separators=(',',':')).encode()
    receipt={
        'schema':'gpui-hosted-execution-inventory-v2','logical_root':str(root),
        'source_commit':manifest['source']['head'],'source_tree':manifest['source']['tree'],
        'runtime_inventory_sha256':hashlib.sha256(inventory_bytes).hexdigest(),
        'runtime_inventory_entries':len(rows),
        'build_audit':{'field_manifest_sha256':digest(field),'mozc_build_receipt_sha256':digest(mozc),
                       'moon_db_sha256':digest(root/'profile/moon/lib/core/_build/.moon_db'),
                       'installed_profile_sha256':digest(root/'profile/installed.json'),
                       'trees':{decl['role']:decl['sha256'] for decl in manifest['runtime']['trees']}},
        'host_packages':packages,'host_files':owners,'external_runtime_links':external,
        'loader':loader,'declared_loader_roles':links,
        'loader_environment':{'LC_ALL':'C','HOME':'/nonexistent',
                              'LD_LIBRARY_PATH':['profile/prefix/usr/lib/'+TRIPLET,
                                                 'profile/prefix/usr/lib/'+TRIPLET+'/weston']},
        'remaining_scope':'No entry point, IPC, live dlopen or screenshot tested; declared plugins are not evidence of actual use.',
        'native_status':'NOT_RUN','approved_for_execution':False,
    }
    (out/'execution-inventory.json').write_text(json.dumps(receipt,indent=2,sort_keys=True)+'\n')
