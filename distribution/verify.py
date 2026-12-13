"""Validate project assets, and optionally a packaged x64 GUI binary."""
from pathlib import Path
from struct import unpack_from
import sys


def validate_icon(path, executable=None):
    icon = path.read_bytes()
    reserved, kind, count = unpack_from("<HHH", icon)
    assert (reserved, kind) == (0, 1)
    sizes = set()
    for i in range(count):
        w, h, n, start = unpack_from("<BB6xII", icon, 6 + 16*i)
        assert w == h and 0 < n <= len(icon) - start
        if executable and (w or 256) in {16, 32, 48, 256}:
            assert icon[start:start+n] in executable, f"Missing embedded icon {w or 256}"
        sizes.add(w or 256)
    assert sizes >= {16, 32, 48, 256}, sizes


def validate_windows(path):
    exe = path.read_bytes()
    pe, = unpack_from("<I", exe, 60)
    assert exe[:2] == b"MZ" and exe[pe:pe+4] == b"PE\0\0"
    assert unpack_from("<H", exe, pe+4)[0] == 0x8664, "Expected x86-64"
    assert unpack_from("<H", exe, pe+24+68)[0] == 2, "Expected Windows GUI"
    assert "Alien Ant Farm".encode("utf-16-le") in exe, "Missing product name"
    validate_icon(Path("art/icon.ico"), exe)
    with path.with_suffix(".pck").open("rb") as pkg:
        assert pkg.read(4) == b"GDPC", "Invalid Godot pack"


validate_icon(Path("art/icon.ico"))
assert len(list(Path("art").glob("*OFL*.txt"))) >= 2, "Missing font licenses"
for asset in Path("art").rglob("*"):
    if asset.is_file():
        assert asset.stat().st_size and not asset.read_bytes().startswith(
            b"version https://git-lfs.github.com/spec"), asset
if len(sys.argv) > 1:
    validate_windows(Path(sys.argv[1]))
print("Asset checks passed")
