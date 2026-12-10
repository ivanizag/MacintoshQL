#!/usr/bin/env python3
"""Build a program with QMAC and QLINK, run in sQLux, from a QMake link file.

    tools/qlmake.py --tree m=third_party/minerva --link dev7_m_rom_link \
                    --param english --pad 0xc000 --work build/minerva \
                    --out build/minerva/minerva.bin

This does what QMake does, without QMake (which needs the Pointer
Environment), for Minerva's ROM/link and for our own link files:

1. Each tree is copied to WORK/NAME, so that the QDOS names the sources use,
   dev7_m_ss_init_asm and the like, find it with dev7_ mapped to WORK.
2. The link file names what to link: object files (_rel) and libraries
   (_lib). A library, dev7_m_ss_lib, is the object files listed in the cct
   file of its directory, one after the other. Every source behind them is
   assembled with QMAC, in sQLux runs side by side, one a processor
   (--jobs), each with its share of the sources: QMAC takes about a second
   a source, and one sQLux runs on one processor.
3. The libraries are put together here, on the host.
4. QLINK links them, in a second sQLux run, following the link file with the
   QMake parameters #0, #1... replaced and its "program" line taken out
   (that line is QMake's, not the linker's).

The logs of both runs, and the error listing of every source, are left in
WORK; the linker's map goes beside the image. The exit status is 0 when the
image was made.
"""
import argparse, os, re, shutil, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor

SQLUX_ROMS = '/opt/sqlux/roms'
SQLUX_ROM = 'Minerva_1.98a1.bin'      # the ROM sQLux runs the tools under
TOOLKIT = 'TK232.rom'                 # Toolkit II, for EW
QMAC_DIR = '/opt/qmac'


def find(base, qname):
    """the host path of a QDOS name under base (dev7_ stripped), or None.
    Each _ may be a directory separator or part of the name, and a host
    dot reads as an underscore, as sQLux's qdos-like mapping does."""
    parts = qname.split('_')

    def walk(directory, i):
        if i == len(parts):
            return None
        try:
            entries = os.listdir(directory)
        except OSError:
            return None
        for j in range(len(parts), i, -1):
            name = '_'.join(parts[i:j]).lower()
            for e in entries:
                if e.lower().replace('.', '_') != name:
                    continue
                path = os.path.join(directory, e)
                if j == len(parts):
                    return path
                if os.path.isdir(path):
                    found = walk(path, j)
                    if found:
                        return found
        return None

    return walk(base, 0)


def strip_dev(name):
    if not name.lower().startswith('dev7_'):
        raise SystemExit(f'not on dev7_: {name}')
    return name[5:]


def read_link(path, params):
    """the program name and the linker commands of a QMake link file, with
    the parameters #0, #1... replaced"""
    program, commands = None, []
    for line in open(path):
        line = line.rstrip('\n')
        for i, value in enumerate(params):
            line = line.replace(f'#{i}', value)
        words = line.split()
        if words and words[0].lower() == 'program':
            program = words[1]
        else:
            commands.append(line)
    return program, commands


def cct_of(work, lib):
    """the cct file of a library name such as dev7_m_tb_english_lib"""
    d = find(work, strip_dev(lib)[:-len('_lib')])
    if not d or not os.path.isdir(d):
        raise SystemExit(f'no directory for {lib}')
    return os.path.join(d, 'cct'), os.path.join(d, 'lib')


def rels_of(cct):
    return [l.strip() for l in open(cct) if l.strip() and not l.startswith('*')]


def run_sqlux(work, basic, log, timeout):
    """run a SuperBASIC program in sQLux; the program writes its log to
    dev7_LOG and ends with EMU_EXIT, 0 when everything went right. The
    program and the emulator's settings are named after the log, so that
    runs with different logs can go side by side in one WORK"""
    run = log.lower() + '_bas'
    with open(os.path.join(work, run), 'w') as f:
        f.write('\n'.join(basic) + '\n')
    logpath = os.path.join(work, log)
    if os.path.exists(logpath):
        os.remove(logpath)
    ini = os.path.join(work, log.lower() + '.ini')
    with open(ini, 'w') as f:
        f.write(f'''SYSROM = {SQLUX_ROM}
ROMDIR = {SQLUX_ROMS}/
ROMIM = {TOOLKIT}
RAMTOP = 4096
FAST_STARTUP = 1
SKIP_BOOT = 1
SOUND = 0
CPU_HOG = 1
SPEED = 0
DEVICE = DEV7,{os.path.abspath(work)}/,qdos-like
DEVICE = DEV8,{QMAC_DIR}/,qdos-like
''')
    # QMAC and QLINK wait for a key when they find errors, and there is no
    # one at the keyboard: the log is watched, and the run stopped as soon as
    # it reports errors
    p = subprocess.Popen(['sqlux', '-f', ini, '-v', '0', '-b', f'LRUN dev7_{run}'],
                         cwd=work, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    deadline, status = time.time() + timeout, None
    while status is None:
        try:
            status = p.wait(timeout=0.5)
        except subprocess.TimeoutExpired:
            if time.time() > deadline:
                status = 'timeout'
            elif os.path.exists(logpath) and reports_errors(open(logpath, encoding='latin-1').read()):
                status = 'errors'
            if status:
                p.kill()
                p.wait()
    out = p.stdout.read().decode('latin-1')
    text = open(logpath, encoding='latin-1').read().replace('\r', '') if os.path.exists(logpath) else ''
    return status, text, out


def basic_header(log):
    return [
        f'100 OPEN_NEW#3,dev7_{log}',
        '110 WHEN ERRor',
        '120   PRINT#3;"BASIC ERROR ";ERNUM;" AT LINE ";ERLIN',
        '130   CLOSE#3: EMU_EXIT 2',
        '140 END WHEN',
    ]


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--tree', action='append', default=[], required=True,
                    metavar='NAME=PATH',
                    help='copy PATH to WORK/NAME, so dev7_NAME_ reaches it; '
                    'a later tree with the same NAME is copied over it')
    ap.add_argument('--link', required=True,
                    help='the link file, as a QDOS name on dev7_')
    ap.add_argument('--work', required=True, help='where to build')
    ap.add_argument('--param', action='append', default=[],
                    help='what #0, #1... of the link file stand for')
    ap.add_argument('--out', required=True, help='the image to write')
    ap.add_argument('--pad', type=lambda v: int(v, 0), default=0,
                    help='pad the image with zeros to this size')
    ap.add_argument('--pic', action='store_true',
                    help='fail on any absolute reference to a label: QLINK '
                    'puts a run time relocation table over the start of the '
                    'image when there is one')
    ap.add_argument('--timeout', type=int, default=300)
    ap.add_argument('--jobs', type=int, default=os.cpu_count() or 1,
                    help='sQLux runs that assemble side by side; one a '
                    'processor if not said')
    a = ap.parse_args()

    work = os.path.abspath(a.work)
    copied = set()
    for tree in a.tree:
        name, path = tree.split('=', 1)
        dest = os.path.join(work, name)
        if name not in copied:
            shutil.rmtree(dest, ignore_errors=True)
            copied.add(name)
        shutil.copytree(path, dest, dirs_exist_ok=True,
                        ignore=shutil.ignore_patterns('.git', '*.zip'))

    linkpath = find(work, strip_dev(a.link))
    if not linkpath:
        raise SystemExit(f'no link file {a.link}')
    program, commands = read_link(linkpath, a.param)

    # what to assemble: every object file of every library and lone input
    libs, sources = [], []
    for line in commands:
        words = line.split()
        if len(words) < 2 or words[0].lower() != 'input':
            continue
        name = words[1]
        rels = [name]
        if name.lower().endswith('_lib'):
            cct, lib = cct_of(work, name)
            rels = rels_of(cct)
            libs.append((lib, rels))
        for rel in rels:
            if rel.lower().endswith('_rel') and rel[:-4] not in sources:
                sources.append(rel[:-4])

    # 1. assemble, in groups side by side: the biggest sources first, each
    # to the group with the least to do so far
    size = {}
    for src in sources:
        path = find(work, strip_dev(src) + '_asm')
        if not path:
            raise SystemExit(f'no source for {src}')
        size[src] = os.path.getsize(path)
    groups = [[] for _ in range(max(1, min(a.jobs, len(sources))))]
    load = [0] * len(groups)
    for src in sorted(sources, key=lambda s: -size[s]):
        g = load.index(min(load))
        groups[g].append(src)
        load[g] += size[src]

    def assemble(i):
        basic = basic_header(f'ASMLOG{i}')
        n = 200
        for src in groups[i]:
            errs = src + '_err'
            basic.append(f'{n} PRINT#3;"ASM {src}": EW dev8_QMAC,#3;"{src} -errors {errs} -nosym"')
            n += 10
        basic += [f'{n} PRINT#3;"ASSEMBLED": CLOSE#3: EMU_EXIT 0']
        return run_sqlux(work, basic, f'ASMLOG{i}', a.timeout)

    with ThreadPoolExecutor(len(groups)) as pool:
        runs = list(pool.map(assemble, range(len(groups))))
    with open(os.path.join(work, 'asm.log'), 'w') as f:
        for i, (status, log, out) in enumerate(runs):
            f.write(f'=== run {i}: sqlux status {status}\n{log}\n--- sqlux ---\n{out}\n')
    status = 'errors' if any(r[0] == 'errors' for r in runs) else 0
    for st, log, out in runs:
        if st != 'errors' and (st != 0 or 'ASSEMBLED' not in log):
            print(log[-3000:], out[-2000:], sep='\n')
            raise SystemExit(f'assembly failed (sqlux status {st}), see {work}/asm.log')
    bad = [s for s in sources if errors_in(work, s, a.pic)]
    if bad:
        for s in bad:
            print(open(find(work, strip_dev(s) + '_err'), encoding='latin-1').read())
        raise SystemExit(f'{len(bad)} sources with errors: {", ".join(bad)}')
    if status == 'errors':
        for st, log, out in runs:
            if st == 'errors':
                print(log[-3000:])
        raise SystemExit(f'the assembler reported errors, see {work}/asm.log')

    # 2. the libraries
    for lib, rels in libs:
        with open(lib, 'wb') as out_f:
            for rel in rels:
                path = find(work, strip_dev(rel))
                if not path:
                    raise SystemExit(f'{rel} was not made')
                out_f.write(strip_qemulator(open(path, 'rb').read()))

    # 3. link
    linkfile = os.path.join(work, 'out_link')
    with open(linkfile, 'w') as f:
        f.write('\n'.join(commands) + '\n')
    for old in ('out_bin', 'out_map'):
        path = find(work, old)
        if path:
            os.remove(path)
    basic = basic_header('LNKLOG') + [
        '200 PRINT#3;"LINK": EW dev8_QLINK;"-with dev7_out_link -prog dev7_out_bin -list dev7_out_map"',
        '210 PRINT#3;"LINKED": CLOSE#3: EMU_EXIT 0',
    ]
    # QLINK waits for a key when it finds errors: a short timeout
    status, log, out = run_sqlux(work, basic, 'LNKLOG', 60)
    open(os.path.join(work, 'link.log'), 'w').write(log + '\n--- sqlux ---\n' + out)
    image = find(work, 'out_bin')
    mapfile = find(work, 'out_map')
    maptext = open(mapfile, encoding='latin-1').read() if mapfile else ''
    if status != 0 or 'LINKED' not in log or not image or link_errors(maptext):
        print(maptext[-3000:], log, out[-2000:], sep='\n')
        raise SystemExit(f'link failed (sqlux status {status}), see {work}/link.log')

    # 4. the image, padded if asked, and the linker's map beside it
    data = strip_qemulator(open(image, 'rb').read())
    if a.pad and len(data) > a.pad:
        raise SystemExit(f'the image is {len(data)} bytes, more than {a.pad}')
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    open(a.out, 'wb').write(data + bytes(max(0, a.pad - len(data))))
    open(os.path.splitext(a.out)[0] + '.map', 'w').write(maptext)
    print(f'{a.out}: {len(data)} bytes ({program} in QMake terms)')


def reports_errors(log):
    """whether QMAC's report in a log counts any error"""
    return any(int(n) for n in re.findall(r'TOTAL ERRORS\s+(\d+)', log))


def link_errors(maptext):
    m = re.search(r'TOTAL ERRORS\s+(\d+)', maptext)
    return bool(m and int(m.group(1)))


def errors_in(work, src, pic=False):
    """whether the error listing of a source reports errors, or with pic a
    reference that needs run time relocation (QMAC's warning 5F)"""
    path = find(work, strip_dev(src) + '_err')
    if not path:
        return False
    text = open(path, encoding='latin-1').read()
    if pic and 'WARNING 5F' in text:
        return True
    m = re.search(r'TOTAL ERRORS\s+(\d+)', text)
    return bool(m and int(m.group(1)))


def strip_qemulator(data):
    """the file without the header sQLux puts in front of typed files"""
    if data.startswith(b']!QDOS File Header'):
        return data[data[19] * 2:]
    return data


if __name__ == '__main__':
    main()
