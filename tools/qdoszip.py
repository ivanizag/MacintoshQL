#!/usr/bin/env python3
"""Unpack a zip made on QDOS, keeping the QDOS file headers.

    tools/qdoszip.py ARCHIVE.zip DESTDIR [NAME...]

QDOS executables need their file header: the file type (1 for a program)
and the size of the data space the job gets.  A zip made on QDOS keeps that
header in an extra field (id $fb4a, "QDOS02" then the 64 byte header), which
a host unzip throws away.  This unpacks the named members (all of them if
none are named) and writes the ones with a type other than 0 with the
Q-emulator header in front, "]!QDOS File Header" and 30 bytes in all, which
sQLux reads on its host filesystem.
"""
import os, struct, sys, zipfile

QDOS_EXTRA = 0xfb4a


def qdos_header(info):
    """the 64 byte QDOS header of a member, or None"""
    extra, p = info.extra, 0
    while p + 4 <= len(extra):
        ident, size = struct.unpack('<HH', extra[p:p + 4])
        data = extra[p + 4:p + 4 + size]
        if ident == QDOS_EXTRA and data[:4] == b'QDOS' and len(data) >= 8 + 64:
            return data[8:8 + 64]
        p += 4 + size
    return None


def qemulator(header, body):
    """the file as sQLux wants it: the short Q-emulator header, then the body"""
    access, ftype = header[4], header[5]
    datalen = header[6:10]                # big endian, as QDOS keeps it
    if ftype == 0:
        return body
    h = b']!QDOS File Header' + bytes([0, 15, access, ftype]) + datalen + bytes(4)
    assert len(h) == 30
    return h + body


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    archive, dest, names = sys.argv[1], sys.argv[2], sys.argv[3:]
    os.makedirs(dest, exist_ok=True)
    with zipfile.ZipFile(archive) as z:
        for info in z.infolist():
            if info.is_dir() or (names and info.filename not in names):
                continue
            body = z.read(info)
            header = qdos_header(info)
            if header is not None:
                body = qemulator(header, body)
            out = os.path.join(dest, os.path.basename(info.filename))
            with open(out, 'wb') as f:
                f.write(body)


if __name__ == '__main__':
    main()
