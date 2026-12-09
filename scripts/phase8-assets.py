#!/usr/bin/env python3
"""Prepare PNG imports for a PICO-8 cartridge (Python 3.11+ and Pillow).

Explicit placements pin the entire cropped sheet without wrapping. Automatic
placements pack individual tiles, in manifest and source row order. Map value
zero means empty. Any map rows reserve the shared lower half of graphics RAM;
nonzero map references (including shared RAM), flags, and drawn sprites are
protected. Only an explicit placement with replace=true may overwrite those
cells. It may never overwrite another import. Flags and map rows aren't edited.
"""

import os
import re
import sys
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path

PALETTE = tuple(
    bytes.fromhex(rgb)
    for rgb in (
        "000000 1d2b53 7e2553 008751 ab5236 5f574f c2c3c7 fff1e8 "
        "ff004d ffa300 ffec27 00e436 29adff 83769c ff77a8 ffccaa"
    ).split()
)
HEX = b"0123456789abcdef"
KEYWORDS = set(
    "and break do else elseif end false for function goto if in local nil not or repeat return then true until while".split()
)
HEADER = re.compile(rb"^__([\w:.\-]+)__[ \t]*\r?(?:\n|\Z)", re.M)


def bounded(path: Path, limit: int) -> bytes:
    with path.open("rb") as stream:
        data = stream.read(limit + 1)
    if len(data) > limit:
        raise ValueError(f"{path}: file exceeds {limit} bytes")
    return data


def number(value: str, low: int, high: int, field: str) -> int:
    if re.fullmatch(r"[0-9]{1,9}", value) and low <= (n := int(value)) <= high:
        return n
    raise ValueError(f"{field}: expected integer {low}..{high}, got {value!r}")


@dataclass(frozen=True)
class Asset:
    name: str
    path: Path
    tile: tuple[int, int] | None
    at: int | None
    replace: bool
    region: tuple[int, int, int, int] | None


def spec(path: Path) -> list[Asset]:
    data = bounded(path, 4 << 20)
    if not data:
        return []
    fields = os.fsdecode(data).split("\0")
    if fields.pop() or len(fields) % 10:
        raise ValueError(f"{path}: expected ten NUL-terminated fields per asset")
    if len(fields) > 2560:
        raise ValueError(f"{path}: more than 256 assets cannot fit")
    names: set[str] = set()
    result = []
    for i in range(0, len(fields), 10):
        name, file, tw, th, at, replace, x, y, w, h = fields[i : i + 10]
        if (
            not re.fullmatch("[a-z][a-z0-9_]*", name)
            or name in KEYWORDS
            or name in names
        ):
            raise ValueError(f"{path}: invalid or duplicate asset name {name!r}")
        names.add(name)
        if not Path(file).is_absolute() or replace not in ("true", "false"):
            raise ValueError(
                f"{name}: expected absolute PNG path and true/false replace field"
            )
        tile = None
        if tw or th:
            tile = (
                number(tw, 8, 128, f"{name}.tile width"),
                number(th, 8, 128, f"{name}.tile height"),
            )
        region = None
        if x or y or w or h:
            region = (
                number(x, 0, 1 << 24, f"{name}.x"),
                number(y, 0, 1 << 24, f"{name}.y"),
                number(w, 1, 1 << 24, f"{name}.width"),
                number(h, 1, 1 << 24, f"{name}.height"),
            )
        result.append(
            Asset(
                name,
                Path(file),
                tile,
                number(at, 0, 255, f"{name}.at") if at else None,
                replace == "true",
                region,
            )
        )
    return result


def base_memory(base: str) -> tuple[list[bytearray], set[int]]:
    rows = [bytearray(b"0" * 128) for _ in range(128)]
    protected: set[int] = set()
    seen: set[bytes] = set()
    has_map_data = False
    data = bounded(Path(base), 16 << 20) if base else b""
    for match in HEADER.finditer(data):
        section = match[1]
        if section not in (b"gfx", b"gff", b"map"):
            continue
        following = HEADER.search(data, match.end())
        end = following.start() if following else len(data)
        if end - match.end() > 128 << 10:
            raise ValueError(f"{base}: oversized __{section.decode()}__ section")
        lines = data[match.end() : end].splitlines()
        while lines and not lines[-1].strip():
            lines.pop()
        height, width = {b"gfx": (128, 128), b"gff": (2, 256), b"map": (64, 256)}[
            section
        ]
        if section in seen or len(lines) > height:
            raise ValueError(
                f"{base}: duplicate or oversized __{section.decode()}__ section"
            )
        seen.add(section)
        for y, line in enumerate(lines):
            line = line.strip().lower()
            if (
                len(line) > width
                or not re.fullmatch(b"[0-9a-f]*", line)
                or (section != b"gfx" and len(line) % 2)
            ):
                raise ValueError(
                    f"{base}: malformed __{section.decode()}__ row {y + 1}"
                )
            if section == b"gfx":
                rows[y][: len(line)] = line
                protected.update(
                    y // 8 * 16 + x // 8 for x, c in enumerate(line) if c != 48
                )
            elif section == b"gff":
                protected.update(
                    y * 128 + x
                    for x, flag in enumerate(bytes.fromhex(line.decode()))
                    if flag
                )
            else:
                protected.update(
                    value for value in bytes.fromhex(line.decode()) if value
                )
                has_map_data |= bool(line)
    # Tile zero is an empty map cell, but may still have graphics or flags.
    # Exclude zero from map references only, not from those independent uses.
    if has_map_data:
        protected.update(range(128, 256))
        for row in rows[64:]:
            protected.update(
                int(row[x : x + 2][::-1], 16)
                for x in range(0, 128, 2)
                if row[x : x + 2] != b"00"
            )
    return rows, protected


@lru_cache(maxsize=4096)
def nearest(r: int, g: int, b: int) -> int:
    return min(
        range(1, 16),
        key=lambda k: (
            (r - PALETTE[k][0]) ** 2
            + (g - PALETTE[k][1]) ** 2
            + (b - PALETTE[k][2]) ** 2
        ),
    )


def allocate(at: int | None, w: int, h: int, blocked: set[int], used: set[int]) -> int:
    for start in range(256) if at is None else (at,):
        if start % 16 + w > 16 or start // 16 + h > 16:
            continue
        cells = {start + y * 16 + x for y in range(h) for x in range(w)}
        if conflict := cells & used:
            if at is not None:
                raise ValueError(f"overlaps another import at sprite {min(conflict)}")
        elif conflict := cells & blocked:
            if at is not None:
                raise ValueError(
                    f"base sprite {min(conflict)} is reserved; use replace=true to overwrite"
                )
        else:
            used.update(cells)
            return start
    raise ValueError(
        f"{w * 8}x{h * 8} rectangle does not fit "
        + ("at any free position" if at is None else f"at sprite {at}")
    )


def import_asset(
    a: Asset, rows: list[bytearray], protected: set[int], used: set[int]
) -> str:
    from PIL import Image, PngImagePlugin

    if a.path.stat().st_size > 64 << 20:
        raise ValueError("PNG exceeds 64 MiB")
    with Image.open(a.path, formats=("PNG",)) as im:
        if not isinstance(im, PngImagePlugin.PngImageFile):
            raise ValueError("expected PNG file")
        if im.width * im.height > 1 << 24 or im.n_frames != 1:
            raise ValueError(
                f"expected static PNG of at most 16 Mi pixels, got {im.width}x{im.height}"
            )
        x, y, w, h = a.region or (0, 0, im.width, im.height)
        tw, th = a.tile or (w, h)
        if x + w > im.width or y + h > im.height:
            raise ValueError(
                f"region {(x, y, w, h)} outside {im.width}x{im.height} PNG"
            )
        if tw % 8 or th % 8 or tw > 128 or th > 128 or w % tw or h % th:
            raise ValueError(
                f"{w}x{h} region must divide into {tw}x{th} tiles with 8-pixel multiples up to 128"
            )
        if w * h > (256 - len(used)) * 64:
            raise ValueError(f"{w}x{h} region exceeds remaining sprite capacity")
        starts = []
        if a.at is not None:
            allocate(a.at, w // 8, h // 8, set() if a.replace else protected, used)
        for sy in range(0, h, th):
            for sx in range(0, w, tw):
                starts.append(
                    a.at + sy // 8 * 16 + sx // 8
                    if a.at is not None
                    else allocate(None, tw // 8, th // 8, protected, used)
                )
        rgba = im.crop((x, y, x + w, y + h)).convert("RGBA").tobytes()
    lossy = partial = 0
    for i, at in enumerate(starts):
        sx, sy = i % (w // tw) * tw, i // (w // tw) * th
        for dy in range(th):
            row = rows[at // 16 * 8 + dy]
            for dx in range(tw):
                off = ((sy + dy) * w + sx + dx) * 4
                r, g, b, alpha = rgba[off : off + 4]
                k = nearest(r, g, b) if alpha >= 128 else 0
                partial += 0 < alpha < 255
                lossy += alpha >= 128 and PALETTE[k] != rgba[off : off + 3]
                row[at % 16 * 8 + dx] = HEX[k]
    if lossy or partial:
        print(
            f"{a.path} ({a.name}): {lossy} off-palette pixels mapped, {partial} partial alpha pixels thresholded",
            file=sys.stderr,
        )
    return "{" + ",".join(map(str, starts)) + "}" if a.tile else str(starts[0])


def prepare(work: Path, base: str) -> None:
    assets = spec(work / "assets.spec")
    if not assets:
        (work / "sprites.lua").write_bytes(b"")
        (work / "graphics").write_bytes(b"")
        return
    rows, protected = base_memory(base)
    used: set[int] = set()
    refs: dict[str, str] = {}
    for asset in sorted(assets, key=lambda a: a.at is None):
        try:
            refs[asset.name] = import_asset(asset, rows, protected, used)
        except ImportError as exc:
            raise ValueError(
                "PNG imports require Pillow; install Pillow or run with uv run --with Pillow"
            ) from exc
        except Exception as exc:
            raise ValueError(f"{asset.path} ({asset.name}): {exc}") from exc
    fields = ",".join(f"{a.name}={refs[a.name]}" for a in assets)
    (work / "sprites.lua").write_text(
        "local sprites={" + fields + "}\n", encoding="ascii"
    )
    (work / "graphics").write_bytes(b"\n".join(rows) + b"\n")


if __name__ == "__main__":
    if len(sys.argv) != 4 or sys.argv[1] != "prepare":
        sys.exit(
            "usage: phase8-assets.py prepare WORK BASE (use empty BASE for a blank cart)"
        )
    try:
        prepare(Path(sys.argv[2]), sys.argv[3])
    except (OSError, ValueError) as error:
        sys.exit(f"phase8-assets: {error}")
