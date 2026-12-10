#!/usr/bin/env python3
"""Download QL software and make a disk with a shelf full of it.

    tools/getsoft.py fetch                  download what tools/library.txt
                                            lists into the cache
    tools/getsoft.py library DISK [--all] [--classics] [--shelf N] [--blanks N] [--rom ROM]
                     [--toolkit ROM]
                                            a disk with every program that
                                            works on the shelf, one a cartridge
    tools/getsoft.py toolkit OUT            Toolkit II, the ROM image for the
                                            QL's ROM port, from Marcel Kilgus's
                                            release, into OUT
    tools/getsoft.py survey DIR [NAME ...] [--all]
                                            the cartridges, as QLay images in
                                            DIR, with a list.txt for the tests'
                                            survey of real software
                                            (tests/software_test.go)

tools/library.txt says what there is: a program a line, where it comes from,
the SHA-256 of what is downloaded, whether it works here and how it starts.
Nothing downloaded goes in this repository: the files are kept in
build/soft/cache, or the directory MQL_CACHE names, and a download that does
not have the SHA-256 it had when the list was written is never used.

Each program is made a cartridge of its own, named as the list names it,
with a boot that starts it, so that it starts as a QL starts it, F1 running
mdv1_boot, or with LRUN mdv1_boot. On the library's disk the cartridge in
mdv1_ is its catalogue, with how to change the cartridges (the keypad's 7)
and what is on the shelf. A cartridge is made from
  - a QLay image (.mdv), in a zip or not: its files, read back, and its
    boot, or one the list gives;
  - a zip of QDOS files: what is in it, the directories taken away, files
    for the PC (PDF, Word, pictures) left out, and its boot, or one the
    list gives, or one made for its one program, a job (EXEC_W) or a
    SuperBASIC one (LRUN).
What the files say of a floppy or a hard disk (flp1_, win1_) is made mdv1_,
in the boot, in SuperBASIC and in the programs (the same length): everything
is on the one cartridge.

The lines of tools/library.txt:

    NAME | URL | SHA-256 | VERDICT [| OPTION ...]

VERDICT is 'ok' for a program that works, or 'no: why' for one that does not,
or 'untested'. The OPTIONs:
    member: PATH   the file in the zip downloaded that is the program, a
                   QLay image or a zip
    boot: LINE     the boot, a line of SuperBASIC (more, more lines)
    start: KEY     the key that starts the QL for it, F1 if not said: F2 for
                   one whose windows are those of a TV, F4 for one that
                   wants the second screen's memory free
    type: LINE     typed in once it is going, for the survey
    sub: OLD => NEW  text of its SuperBASIC programs changed, to put right
                   what Toolkit II takes otherwise than Minerva did
    pe             it wants the pointer environment: ptr_gen and wman go on
                   the cartridge, and the boot loads them first
    hotkeys        the pointer environment with the hotkey system too,
                   hot_rext, which brings the Things that some programs
                   (QPAC2) are made of
    add: URL SHA   another download whose files go on the same cartridge
    file: PATH => NAME
                   a file of the downloads (zips), by its path in the zip,
                   put on the cartridge as NAME: with any file: option only
                   the files named go on, which is how two files of the
                   same name in different directories are both kept
    classic        one of the classics: the best known of the QL's software,
                   on the smaller disk of `library --classics`
    drop: NAME     a file of the zip left off the cartridge, by its QDOS
                   name (* and ? match any characters), to make room
    note: TEXT     what to know about it, for the catalogue
"""
import argparse
import fnmatch
import hashlib
import io
import os
import re
import sys
import time
import urllib.parse
import urllib.request
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import mqlhd       # noqa: E402

LIST = os.path.join(ROOT, 'tools', 'library.txt')
CACHE = os.environ.get('MQL_CACHE') or os.path.join(ROOT, 'build', 'soft', 'cache')
BUILD = os.path.join(ROOT, 'build')
# files for the PC, of no use on a QL
PC_FILES = ('.pdf', '.doc', '.docx', '.rtf', '.odt', '.jpg', '.jpeg', '.png',
            '.gif', '.bmp', '.htm', '.html', '.css', '.ico', '.url', '.lnk')
DEVICES = re.compile(rb'\b(?:flp|win|fdk|fdd|dev|ram|dos|nfa|sfa|mdv)[1-8]_', re.I)
START_KEYS = {'F1': 'Keypad1', 'F2': 'Keypad2', 'F3': 'Keypad3', 'F4': 'Keypad4'}


class Program:
    def __init__(self, line, number):
        fields = [f.strip() for f in line.split('|')]
        if len(fields) < 4:
            sys.exit(f'{LIST}:{number}: NAME | URL | SHA-256 | VERDICT')
        self.name, self.url, self.sha, self.verdict = fields[:4]
        if len(self.name) > 10:
            sys.exit(f'{LIST}:{number}: {self.name}: a medium name is 10 characters at most')
        self.member = self.start = self.note = None
        self.classic = self.pe = self.hotkeys = False
        self.boot, self.typed, self.drop, self.subs = [], [], [], []
        self.adds, self.files = [], []
        for opt in fields[4:]:
            key, _, value = opt.partition(':')
            key, value = key.strip(), value.strip()
            if key == 'member':
                self.member = value
            elif key == 'boot':
                self.boot.append(value)
            elif key == 'start':
                self.start = value
            elif key == 'type':
                self.typed.append(value)
            elif key == 'note':
                self.note = value
            elif key == 'classic':
                self.classic = True
            elif key == 'pe':
                self.pe = True
            elif key == 'hotkeys':
                self.pe = self.hotkeys = True
            elif key == 'add':
                url, _, sha = value.rpartition(' ')
                if not url or len(sha) != 64:
                    sys.exit(f'{LIST}:{number}: add: URL SHA-256')
                self.adds.append((url.strip(), sha))
            elif key == 'file':
                path, sep, name = value.partition('=>')
                if not sep or not name.strip():
                    sys.exit(f'{LIST}:{number}: file: PATH => NAME')
                self.files.append((path.strip(), name.strip()))
            elif key == 'drop':
                self.drop.append(value.lower())
            elif key == 'sub':
                old, sep, new = value.partition('=>')
                if not sep:
                    sys.exit(f'{LIST}:{number}: sub: OLD => NEW')
                self.subs.append((old.strip().encode('latin-1'), new.strip().encode('latin-1')))
            else:
                sys.exit(f'{LIST}:{number}: {opt!r}: no such option')

    @property
    def works(self):
        return self.verdict == 'ok'

    @property
    def cached(self):
        return cached_path(self.url)

    def downloads(self):
        """what is downloaded for it: (URL, SHA-256, where it is kept)"""
        return [(self.url, self.sha, self.cached)] + \
            [(url, sha, cached_path(url)) for url, sha in self.adds]


def cached_path(url):
    """where a download is kept in the cache"""
    name = urllib.parse.unquote(urllib.parse.urlparse(url).path).rstrip('/')
    parts = name.split('/')
    return os.path.join(CACHE, '_'.join(parts[-2:]))


def programs():
    found, names = [], set()
    with open(LIST, encoding='utf-8') as f:
        for number, line in enumerate(f, 1):
            if not line.strip() or line.startswith('#'):
                continue
            p = Program(line, number)
            if p.name.lower() in names:
                sys.exit(f'{LIST}:{number}: {p.name} twice')
            names.add(p.name.lower())
            found.append(p)
    return found


# Downloads

def download(url, path):
    req = urllib.request.Request(url, headers={'User-Agent': 'MacintoshQL getsoft'})
    with urllib.request.urlopen(req, timeout=120) as r:
        data = r.read()
    with open(path + '.part', 'wb') as f:
        f.write(data)
    os.replace(path + '.part', path)


def fetch(progs):
    os.makedirs(CACHE, exist_ok=True)
    done, failed = set(), 0
    for url, path in [(u, c) for p in progs for u, _, c in p.downloads()]:
        if path in done:
            continue
        done.add(path)
        if os.path.exists(path):
            continue
        print('fetching', url)
        try:
            download(url, path)
        except OSError as e:
            print(f'  {url}: {e}', file=sys.stderr)
            failed += 1
        time.sleep(0.2)                 # gently: one site has most of them
    if failed:
        print(f'{failed} downloads failed', file=sys.stderr)


def data_of(p):
    """what was downloaded for a program, checked"""
    if not os.path.exists(p.cached):
        raise LookupError(f'not downloaded: tools/getsoft.py fetch')
    data = open(p.cached, 'rb').read()
    sha = hashlib.sha256(data).hexdigest()
    if sha != p.sha:
        raise LookupError(f'{p.cached} has changed since the list was written (SHA-256 {sha})')
    if p.member:
        with zipfile.ZipFile(io.BytesIO(data)) as z:
            data = z.read(p.member)
    return data, p.member or p.cached


# Cartridges

def zip_files(data):
    """the files of a zip, as QDOS ones: the directories taken away, files
    for the PC left out, name.ext made name_ext, and a job that has
    no QDOS header but has its data space at the end ('XTcc') made a job"""
    path = os.path.join(CACHE, '.member.zip')
    with open(path, 'wb') as f:
        f.write(data)
    try:
        with zipfile.ZipFile(path) as z:
            infos = [(i, mqlhd.qdoszip.qdos_header(i)) for i in z.infolist() if not i.is_dir()]
            files = [(i.filename, z.read(i), h) for i, h in infos]
    finally:
        os.remove(path)
    kept, seen = [], set()
    for name, body, h in files:
        base = name.rsplit('/', 1)[-1]
        if not base or base.startswith('.') or '__MACOSX' in name or \
                base.lower().endswith(PC_FILES):
            continue
        ftype = h[5] if h else 0
        datas = int.from_bytes(h[6:10], 'big') if h else 0
        # QDOS zip makes a name's last _ a . as it zips, for the PC
        base = base.replace('.', '_').replace(' ', '_')
        if not h and body[-8:-4] == b'XTcc':
            ftype, datas = 1, int.from_bytes(body[-4:], 'big')
        if ftype and basic_text(body):
            ftype, datas = 0, 0     # a header that says otherwise: Toolkit II's
                                    # LRUN does not load it, Minerva's did
        base = base[:mqlhd.NAME_MAX]
        if base.lower() in seen:
            continue
        seen.add(base.lower())
        kept.append((base, body, ftype, datas))
    return kept


NOT_PROGRAMS = ('config', 'setup', 'install', 'detokenise_obj', 'npipe_rext')


def basic_text(data):
    """whether a file is SuperBASIC, a program's lines"""
    return re.match(rb'\s*\d+\s+\S', data[:200]) is not None and b'\0' not in data[:2000]


def boot_for(p, files):
    """the files with the boot that starts the program"""
    names = [f[0].lower() for f in files]
    if p.boot:
        lines = ''.join(f'{100 + 10 * i} {line}\n' for i, line in enumerate(p.boot))
        return [f for f, n in zip(files, names) if n != 'boot'] + \
            [('boot', lines.encode('latin-1'), 0, 0)]
    if 'boot' not in names:
        boots = [k for k, (f, n) in enumerate(zip(files, names))
                 if n.endswith('boot') and f[2] == 0 and len(f[1]) < 8192 and basic_text(f[1])]
        if len(boots) == 1:
            f = files[boots[0]]
            files = files + [('boot', f[1], 0, 0)]
            names.append('boot')
    if 'boot' in names:
        out = []
        for f, n in zip(files, names):
            if n == 'boot' and f[2] == 0:
                f = (f[0], DEVICES.sub(b'mdv1_', f[1]), 0, 0)
            out.append(f)
        return out
    stem = p.name.lower()
    def pick(cands):
        if len(cands) == 1:
            return cands[0]
        named = [c for c in cands if c.lower().startswith(stem[:5])]
        return named[0] if len(named) == 1 else None
    jobs = [f[0] for f, n in zip(files, names) if f[2] == 1 and n not in NOT_PROGRAMS]
    basic = [f[0] for f, n in zip(files, names)
             if f[2] == 0 and (n.endswith('_bas') or basic_text(f[1]))
             and not n.endswith(('_txt', '_doc'))]
    job = pick(jobs)
    if job:
        line = f'100 EXEC_W "mdv1_{job}"\n'
    elif not jobs and pick(basic):
        line = f'100 LRUN "mdv1_{pick(basic)}"\n'
    else:
        raise LookupError('no boot, and not one program to start')
    return files + [('boot', line.encode('latin-1'), 0, 0)]


def localised(files):
    """the files with what they say of other drives made mdv1_, as the
    names are the same length in programs too"""
    return [(name, DEVICES.sub(b'mdv1_', data), ftype, datas)
            for name, data, ftype, datas in files]


def checked(path, sha):
    """a download, checked against the SHA-256 the list gives"""
    if not os.path.exists(path):
        raise LookupError(f'not downloaded: tools/getsoft.py fetch')
    data = open(path, 'rb').read()
    if hashlib.sha256(data).hexdigest() != sha:
        raise LookupError(f'{path} has changed since the list was written')
    return data


def named_files(p):
    """the files the file: options name, from the zips downloaded, with
    their QDOS headers"""
    members = {}
    for _, sha, path in p.downloads():
        with zipfile.ZipFile(io.BytesIO(checked(path, sha))) as z:
            for i in z.infolist():
                if i.filename not in members:
                    members[i.filename] = (i, z.read(i))
    files = []
    for path, name in p.files:
        if path not in members:
            raise LookupError(f'file: {path}: in none of its downloads')
        i, body = members[path]
        h = mqlhd.qdoszip.qdos_header(i)
        ftype = h[5] if h else 0
        datas = int.from_bytes(h[6:10], 'big') if h else 0
        files.append((name[:mqlhd.NAME_MAX], body, ftype, datas))
    return files


def build(p):
    """the QLay image of a program's cartridge"""
    if p.files:
        return finish(p, named_files(p))
    data, what = data_of(p)
    if len(data) == mqlhd.MDV_LEN:
        image = mqlhd.repaired(what, data)
        files = mqlhd.files_of(image)
        if not p.boot and not p.subs and not p.pe and \
                'boot' in (f[0].lower() for f in files):
            return mqlhd.renamed(image, p.name) # as it is: it starts by itself
    elif data[:2] == b'PK':
        files = [f for f in zip_files(data)
                 if not any(fnmatch.fnmatch(f[0].lower(), d) for d in p.drop)]
    else:
        raise LookupError(f'{what}: neither a QLay image nor a zip')
    return finish(p, files)


def finish(p, files):
    """the cartridge of the files: its boot, the pointer environment if it
    wants it, and its substitutions"""
    files = localised(boot_for(p, files))
    if p.pe:
        files = with_pe(files, p.hotkeys)
    for old, new in p.subs:
        files = [(n, d.replace(old, new) if t == 0 and basic_text(d) else d, t, s)
                 for n, d, t, s in files]
    try:
        return mqlhd.cartridge(p.name, files, keep=True)
    except SystemExit:
        size = sum(len(f[1]) for f in files)
        raise LookupError(f'{size // 1024}K of files do not fit a cartridge')


def catalogue(progs):
    """the catalogue's cartridge: a boot that says how to use the shelf, and
    what is on it, and notes_txt with what to know of each program"""
    lines = [
        'MODE 4: WINDOW 448,200,32,16: PAPER 0: INK 4: CLS',
        'CSIZE 2,1: PRINT "MacintoshQL library": CSIZE 0,0: INK 7',
        'PRINT "The keypad\'s 7 shows the drives and the shelf: choose a"',
        'PRINT "cartridge, put it in mdv1_ with 1 and take the drives away"',
        'PRINT "with the keypad\'s 7 again, then LRUN mdv1_boot. F2 or F4:"',
        'PRINT "start the QL with that key for it. COPY mdv1_notes_txt TO"',
        'PRINT "scr shows more. PE: it loads the pointer environment."',
        'PRINT',
    ]
    entries, notes = [], []
    for n, (p, image) in enumerate(progs, 2):
        name = mqlhd.medium(image) or p.name
        mark = f' {p.start}' if p.start in ('F2', 'F4') else ''
        entries.append(f'{n:3} {name}{mark}{" PE" if p.pe else ""}')
        if p.note or mark:
            notes.append(f'{name}: ' + '; '.join(
                x for x in (f'start with{mark}' if mark else '', p.note or '') if x))
    for i in range(0, len(entries), 4):
        row = ''.join(f'{e:<18}' for e in entries[i:i + 4]).rstrip()
        lines.append(f'PRINT "{row}"')
    boot = ''.join(f'{100 + 10 * i} {line}\n' for i, line in enumerate(lines))
    text = '\n'.join(notes) + '\n'
    return mqlhd.cartridge('Catalogue', [('boot', boot.encode('latin-1'), 0, 0),
                                         ('notes_txt', text.encode('latin-1'), 0, 0)])


# The pointer environment, from Dilwyn Jones's page: its files "can now be
# made available free of charge", but they are not part of this repository.
# ptr_gen and wman of one row of his table, which go together and work
# with Minerva.
PE_BASE = 'https://sinclairql.net/djw/pe/'
PE_FILES = [        # zip, its SHA-256, the file in it, its QDOS name
    ('ptrgen206.zip', '5b52d6840f3c3425f398b903093331433ceccb1eea218d3aebbf79526cb8d8af',
     'ptr.gen', 'ptr_gen'),
    ('wman208.zip', 'c12986c6f458cea2acb27d5b2a08e529d12192d32724d52c75b9a58a18f10840',
     'wman', 'wman'),
]
# hot_rext 2.31 of the same row, the hotkey system and the Things, only for
# the programs that want it: 13K that some cartridges have not to spare
HOT_FILE = ('hotrext231_e.zip', '61715a4ceb0cd2437f78e350585f55bd7264e44f7d99e384cdd686da87b5ee10',
            'hot_rext.english', 'hot_rext')


def pe_files(hotkeys=False):
    """the files of the pointer environment, downloaded once into the cache"""
    os.makedirs(CACHE, exist_ok=True)
    files = []
    for zname, sha, member, name in PE_FILES + ([HOT_FILE] if hotkeys else []):
        path = os.path.join(CACHE, 'pe_' + zname)
        if not os.path.exists(path):
            print('fetching', PE_BASE + zname)
            download(PE_BASE + zname, path)
        data = open(path, 'rb').read()
        if hashlib.sha256(data).hexdigest() != sha:
            raise LookupError(f'{path} is not the file it was')
        with zipfile.ZipFile(io.BytesIO(data)) as z:
            files.append((name, z.read(member), 0, 0))
    return files


def with_pe(files, hotkeys=False):
    """the files with the pointer environment's, and a boot that loads it
    (LRESPR, Toolkit II's) in lines before its own"""
    pe = pe_files(hotkeys)
    names = {n for n, *_ in pe}
    files = [f for f in files if f[0].lower() not in names]
    boot = next(f for f in files if f[0].lower() == 'boot')
    text = boot[1]
    first = re.match(rb'\s*(\d+)', text)
    if not first or int(first.group(1)) <= len(pe):
        raise LookupError('its boot leaves no lines before it for the pointer environment')
    lines = b''.join(b'%d LRESPR mdv1_%s\n' % (i + 1, n.encode()) for i, (n, *_) in enumerate(pe))
    return [f for f in files if f is not boot] + pe + [('boot', lines + text, 0, 0)]


# Toolkit II: freely distributed, but not with a licence that says so, so
# downloaded as the software is, and not part of this repository
TOOLKIT_URL = 'https://www.kilgus.net/soft/tk236_rom.zip'
TOOLKIT_SHA = '7596a557f3afeecfb03df7b70d798945bd2a50a403735f3b33cff76434b40cad'
TOOLKIT_ROM = 'TK236.rom'


def toolkit(out):
    os.makedirs(CACHE, exist_ok=True)
    path = os.path.join(CACHE, 'soft_' + TOOLKIT_URL.rsplit('/', 1)[1])
    if not os.path.exists(path):
        print('fetching', TOOLKIT_URL)
        download(TOOLKIT_URL, path)
    data = open(path, 'rb').read()
    if hashlib.sha256(data).hexdigest() != TOOLKIT_SHA:
        sys.exit(f'{path} is not the Toolkit II it was')
    with zipfile.ZipFile(io.BytesIO(data)) as z:
        rom = z.read(TOOLKIT_ROM)
    os.makedirs(os.path.dirname(out) or '.', exist_ok=True)
    with open(out, 'wb') as f:
        f.write(rom)


def library(disk, progs, shelf, rom, tk, blanks=0):
    images = []
    for p in progs:
        try:
            images.append((p, build(p)))
        except LookupError as e:
            print(f'{p.name}: left out: {e}', file=sys.stderr)
    blank = [mqlhd.source(f'blank:Blank{n}') for n in range(1, blanks + 1)]
    shelf = shelf or max(mqlhd.SHELF, len(images) + 1 + blanks + 16)  # room for more
    rd = lambda path: open(path, 'rb').read()
    mqlhd.new(disk, rd(os.path.join(BUILD, 'loader', 'boot.bin')),
              rd(os.path.join(BUILD, 'hdboot', 'hdboot.bin')),
              rd(os.path.join(BUILD, 'hal', 'hal.bin')),
              mqlhd.with_toolkit(rd(rom), rd(tk)) if tk else rd(rom),
              {1: catalogue(images)}, shelf=shelf, extra=[i for _, i in images] + blank)
    print(f'{disk}: {len(images)} programs and {blanks} blank cartridges on a shelf '
          f'of {shelf}, the catalogue in mdv1_')


def survey(out, progs):
    os.makedirs(out, exist_ok=True)
    lines = ['# made by tools/getsoft.py survey: NAME | SOURCE | START | LINE ...']
    for p in progs:
        try:
            image = build(p)
        except LookupError as e:
            print(f'{p.name}: {e}', file=sys.stderr)
            continue
        with open(os.path.join(out, p.name + '.mdv'), 'wb') as f:
            f.write(image)
        fields = [p.name, p.name + '.mdv', START_KEYS.get(p.start or 'F1', 'Keypad1')] + p.typed
        lines.append(' | '.join(fields))
    with open(os.path.join(out, 'list.txt'), 'w') as f:
        f.write('\n'.join(lines) + '\n')
    print(f'{len(lines) - 1} cartridges in {out}: MQL_SOFTWARE={out}/list.txt go test ./tests/ -run TestSoftware')


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    sub = ap.add_subparsers(dest='cmd', required=True)
    sub.add_parser('fetch')
    p = sub.add_parser('library')
    p.add_argument('disk')
    p.add_argument('--all', action='store_true', help='those not known to work too')
    p.add_argument('--classics', action='store_true', help='only the classics')
    p.add_argument('--shelf', type=int)
    p.add_argument('--blanks', type=int, default=0, help='blank cartridges on the shelf too')
    p.add_argument('--rom', default=os.path.join(BUILD, 'mqlrom', 'mqlrom.bin'))
    p.add_argument('--toolkit', default=os.path.join(BUILD, 'toolkit', 'tk2.rom'),
                   help="the ROM port's ROM, '' for none")
    p = sub.add_parser('toolkit')
    p.add_argument('out')
    p = sub.add_parser('survey')
    p.add_argument('dir')
    p.add_argument('names', nargs='*')
    p.add_argument('--all', action='store_true')
    a = ap.parse_args()
    if a.cmd == 'toolkit':
        toolkit(a.out)
        return
    progs = programs()
    if a.cmd == 'fetch':
        fetch(progs)
        return
    if getattr(a, 'names', None):
        want = {n.lower() for n in a.names}
        progs = [p for p in progs if p.name.lower() in want]
    elif not a.all:
        progs = [p for p in progs if p.works]
    if getattr(a, 'classics', False):
        progs = [p for p in progs if p.classic]
    fetch(progs)
    if a.cmd == 'library':
        library(a.disk, progs, a.shelf, a.rom, a.toolkit, a.blanks)
    else:
        survey(a.dir, progs)


if __name__ == '__main__':
    main()
