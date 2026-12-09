#!/usr/bin/env python3
"""Build a ROM from Minerva's sources with QMAC and QLINK, run in sQLux.

    tools/qlmake.py --src third_party/minerva --work build/minerva \
                    --lang english --out build/minerva/minerva.bin

This does what QMake does for Minerva's make.bas, without QMake (which needs
the Pointer Environment):

1. The source tree is copied to WORK/m, so that the QDOS names the sources
   use, dev7_m_ss_init_asm and the like, find it with dev7_ mapped to WORK.
2. ROM/link names the libraries to link.  Each library, dev7_m_ss_lib, is the
   object files listed in the cct file of its directory, one after the other.
   Every source behind them is assembled with QMAC, in one sQLux run.
3. The libraries are put together here, on the host.
4. QLINK links them, in a second sQLux run, following ROM/link with the
   QMake parameter #0 replaced by the language and its "program" line taken
   out (that line is QMake's, not the linker's).

The logs of both runs, and the error listing of every source with errors,
are left in WORK.  The exit status is 0 when the ROM was made.
"""
import argparse, os, re, shutil, subprocess, sys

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


def read_link(path, lang):
    """the program name and the linker commands of ROM/link"""
    program, commands = None, []
    for line in open(path):
        line = line.rstrip('\n').replace('#0', lang)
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
    dev7_LOG and ends with EMU_EXIT, 0 when everything went right"""
    with open(os.path.join(work, 'run.bas'), 'w') as f:
        f.write('\n'.join(basic) + '\n')
    logpath = os.path.join(work, log)
    if os.path.exists(logpath):
        os.remove(logpath)
    ini = os.path.join(work, 'sqlux.ini')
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
    try:
        r = subprocess.run(['sqlux', '-f', ini, '-v', '0', '-b', 'LRUN dev7_run_bas'],
                           cwd=work, timeout=timeout, capture_output=True, text=True)
        status = r.returncode
        out = r.stdout + r.stderr
    except subprocess.TimeoutExpired as e:
        status = 'timeout'
        out = (e.stdout or b'').decode('latin-1') + (e.stderr or b'').decode('latin-1')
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
    ap.add_argument('--src', required=True, help='the Minerva source tree')
    ap.add_argument('--work', required=True, help='where to build')
    ap.add_argument('--lang', default='english', help='english or german')
    ap.add_argument('--out', required=True, help='the ROM image to write')
    ap.add_argument('--overlay', action='append', default=[],
                    help='a tree copied over the sources, for our patches')
    ap.add_argument('--timeout', type=int, default=600)
    a = ap.parse_args()

    work = os.path.abspath(a.work)
    m = os.path.join(work, 'm')
    shutil.rmtree(m, ignore_errors=True)
    shutil.copytree(a.src, m, ignore=shutil.ignore_patterns('.git', '*.zip'))
    for overlay in a.overlay:
        shutil.copytree(overlay, m, dirs_exist_ok=True)

    program, commands = read_link(os.path.join(m, 'ROM', 'link'), a.lang)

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

    # 1. assemble
    basic = basic_header('ASMLOG')
    n = 200
    for src in sources:
        if not find(work, strip_dev(src) + '_asm'):
            raise SystemExit(f'no source for {src}')
        errs = src + '_err'
        basic.append(f'{n} PRINT#3;"ASM {src}": EW dev8_QMAC,#3;"{src} -errors {errs} -nosym"')
        n += 10
    basic += [f'{n} PRINT#3;"ASSEMBLED": CLOSE#3: EMU_EXIT 0']
    status, log, out = run_sqlux(work, basic, 'ASMLOG', a.timeout)
    open(os.path.join(work, 'asm.log'), 'w').write(log + '\n--- sqlux ---\n' + out)
    if status != 0 or 'ASSEMBLED' not in log:
        print(log[-3000:], out[-2000:], sep='\n')
        raise SystemExit(f'assembly failed (sqlux status {status}), see {work}/asm.log')
    bad = [s for s in sources if errors_in(work, s)]
    if bad:
        for s in bad:
            print(open(find(work, strip_dev(s) + '_err'), encoding='latin-1').read())
        raise SystemExit(f'{len(bad)} sources with errors: {", ".join(bad)}')

    # 2. the libraries
    for lib, rels in libs:
        with open(lib, 'wb') as out_f:
            for rel in rels:
                path = find(work, strip_dev(rel))
                if not path:
                    raise SystemExit(f'{rel} was not made')
                out_f.write(strip_qemulator(open(path, 'rb').read()))

    # 3. link
    linkfile = os.path.join(work, 'rom_link')
    with open(linkfile, 'w') as f:
        f.write('\n'.join(commands) + '\n')
    for old in ('rom_bin', 'rom_map'):
        path = find(work, old)
        if path:
            os.remove(path)
    basic = basic_header('LNKLOG') + [
        '200 PRINT#3;"LINK": EW dev8_QLINK;"-with dev7_rom_link -prog dev7_rom_bin -list dev7_rom_map"',
        '210 PRINT#3;"LINKED": CLOSE#3: EMU_EXIT 0',
    ]
    # QLINK waits for a key when it finds errors: a short timeout
    status, log, out = run_sqlux(work, basic, 'LNKLOG', 120)
    open(os.path.join(work, 'link.log'), 'w').write(log + '\n--- sqlux ---\n' + out)
    rom = find(work, 'rom_bin')
    if status != 0 or 'LINKED' not in log or not rom:
        mapfile = find(work, 'rom_map')
        if mapfile:
            print(open(mapfile, encoding='latin-1').read()[-3000:])
        print(log, out[-2000:], sep='\n')
        raise SystemExit(f'link failed (sqlux status {status}), see {work}/link.log')

    # 4. the image, padded to 48K as make_rom does
    data = strip_qemulator(open(rom, 'rb').read())
    if len(data) > 48 * 1024:
        raise SystemExit(f'the ROM is {len(data)} bytes, more than 48K')
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    open(a.out, 'wb').write(data + bytes(48 * 1024 - len(data)))
    print(f'{a.out}: {len(data)} bytes of code ({program} in QMake terms)')


def errors_in(work, src):
    """whether the error listing of a source reports errors"""
    path = find(work, strip_dev(src) + '_err')
    if not path:
        return False
    text = open(path, encoding='latin-1').read()
    m = re.search(r'(\d+)\s+errors?', text, re.I)
    return bool(m and int(m.group(1)))


def strip_qemulator(data):
    """the file without the header sQLux puts in front of typed files"""
    if data.startswith(b']!QDOS File Header'):
        return data[data[19] * 2:]
    return data


if __name__ == '__main__':
    main()
