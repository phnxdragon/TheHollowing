#!/usr/bin/env python3
"""Extract a hash-locked palette from a Godot 4 PCK (or an exe with an embedded PCK)
and check its sha256. Used by CI for QC-053.

  tools/check_pck_palette.py exports/web/index.pck exports/windows/Hollowing.exe
"""
from __future__ import annotations

import hashlib
import struct
import sys
from pathlib import Path

# Hash-locked palettes that must be packed at the INDEX sha256 (QC-053 / M1-35).
LOCKED = [
    ("assets/art/palettes/kesh/tamar_town_dusk.hex",
     "7b21484d9166c443ce40ae558db019c6c01a9d29a271ab4ea530fd04fe66d6af"),
    ("assets/art/palettes/kesh/night_road.hex",
     "f043d58d9c2a5fb3334b35c49f095167883078e1bca2e6e740a9459a5fcf196a"),
    ("assets/art/palettes/shared/mist_gray_ramp_dim.hex",
     "013d4e7fe2c6665a1bce9057f40c45504cb7868b6d69f64b495fb5fdaec43196"),
]
MAGIC = b"GDPC"


def _find_pack(blob: bytes) -> tuple[bytes, int]:
    """Return (pack_bytes, offset_in_file). A standalone PCK starts at 0; an
    embedded Windows pack is found by a GDPC header with format 4 / Godot 4.x."""
    if blob.startswith(MAGIC):
        fmt, maj = struct.unpack_from("<II", blob, 4)
        if fmt in range(1, 8) and maj in (3, 4):
            return blob, 0
    off = 0
    while True:
        i = blob.find(MAGIC, off)
        if i < 0 or i + 20 > len(blob):
            break
        fmt, maj, minor, patch = struct.unpack_from("<IIII", blob, i + 4)
        if fmt in range(1, 8) and maj in (3, 4) and minor < 20:
            return blob[i:], i
        off = i + 4
    raise ValueError("no Godot PCK header found")


def _iter_files(pack: bytes):
    magic, fmt, maj, minor, patch, flags = struct.unpack_from("<4sIIIII", pack, 0)
    if magic != MAGIC:
        raise ValueError("bad magic")
    file_base = 0
    pos = 24
    if flags & 2:  # PACK_REL_FILEBASE
        file_base = struct.unpack_from("<Q", pack, 24)[0]
        pos = 32
    # reserved uint32[16]
    pos += 64
    # Directory is at the end: scan backward window for file_count + first path.
    # Walk every plausible count near the end; the real one yields every path.
    # Faster: search for the first .godot/ exported path's length prefix.
    # We instead find file_count by trying offsets in the last 2 MiB.
    start = max(pos, len(pack) - 2_500_000)
    found = None
    for off in range(start, len(pack) - 8):
        count = struct.unpack_from("<I", pack, off)[0]
        if not (50 <= count <= 20000):
            continue
        ln = struct.unpack_from("<I", pack, off + 4)[0]
        if not (4 <= ln <= 256):
            continue
        path = pack[off + 8 : off + 8 + ln]
        if not (path.startswith(b".godot/") or path.startswith(b"assets/") or path.startswith(b"res://")):
            continue
        files = _walk(pack, off + 4, count, file_base)
        if files is not None:
            found = files
            break
    if found is None:
        raise ValueError("could not parse PCK directory")
    return found


def _walk(pack: bytes, pos: int, count: int, file_base: int):
    files = []
    try:
        for _ in range(count):
            if pos + 4 > len(pack):
                return None
            ln = struct.unpack_from("<I", pack, pos)[0]
            if not (1 <= ln <= 512):
                return None
            pos += 4
            raw = pack[pos : pos + ln]
            pos += ln
            if pos + 36 > len(pack):
                return None
            ofs, size = struct.unpack_from("<QQ", pack, pos)
            pos += 16
            pos += 16  # md5
            flags = struct.unpack_from("<I", pack, pos)[0]
            pos += 4
            name = raw.split(b"\x00", 1)[0].decode("utf-8")
            if name.startswith("res://"):
                name = name[6:]
            files.append((name, file_base + ofs, size, flags))
        return files
    except Exception:
        return None


def extract(pack_path: Path, rel: str) -> bytes:
    blob = pack_path.read_bytes()
    pack, _off = _find_pack(blob)
    files = _iter_files(pack)
    for name, ofs, size, _flags in files:
        if name == rel:
            return pack[ofs : ofs + size]
    names = [n for n, *_ in files if n.endswith(".hex")]
    raise FileNotFoundError("%s not in %s (hex files in pack: %s)" % (rel, pack_path, names))


def check_one(pack_path: Path) -> int:
    fail = 0
    for rel, want in LOCKED:
        try:
            data = extract(pack_path, rel)
        except Exception as e:
            print("PCK_PALETTE path=%s file=%s FAIL %s" % (pack_path, rel, e))
            fail = 1
            continue
        sha = hashlib.sha256(data).hexdigest()
        ok = sha == want
        print(
            "PCK_PALETTE path=%s file=%s sha256=%s %s"
            % (pack_path, rel, sha, "OK" if ok else "FAIL want %s" % want)
        )
        if not ok:
            fail = 1
    return fail


def main(argv: list[str]) -> int:
    if not argv:
        print("usage: check_pck_palette.py <pck-or-exe>...", file=sys.stderr)
        return 2
    fail = 0
    for a in argv:
        fail |= check_one(Path(a))
    return fail


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
