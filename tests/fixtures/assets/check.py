"""Black box checks. Run via tests/assets.sh in a disposable project."""

import os
import re
import signal
import subprocess
import time
from pathlib import Path

from PIL import Image

OUT = Path("release.p8")
PLAYER = Path(os.environ["PLAYER_CART"])
ENTRY = Path("main.lua")
CONF = Path("phase8.config.lua")
HEADER = "pico-8 cartridge // http://www.pico-8.com\nversion 42\n__lua__\n"
# Indices 8, 10, 12, 14 of the classic palette.
COLORS = ("#ff004d", "#ffec27", "#29adff", "#ff77a8")
HERO = "{name='hero',file='../art files/hero.png',at=19}"
HERO_PATH = Path("../art files/hero.png")
TILES = "{name='tiles',file='sheet.png',region={1,3,32,16},tile={16,8}}"
SMALL = "{name='small',file='small.png',tile=8}"


def config(assets: str, entry: str = "main.lua", extra: str = "") -> None:
    CONF.write_text(
        f"return {{entry='{entry}',output='release.p8',assets={assets},{extra}}}\n"
    )


def cli(*args: str) -> str:
    p = subprocess.run(["phase8", *args], capture_output=True, text=True, timeout=60)
    assert p.returncode == 0, (args, p.stdout, p.stderr)
    return p.stdout


def sections(path: Path) -> dict[str, str]:
    # Keep section delimiters out of their contents, including the final newline.
    parts = re.split(r"^__(\w+)__\n", path.read_text(), flags=re.M)
    return dict(zip(parts[1::2], parts[2::2], strict=True))


def gfx(path: Path) -> list[str]:
    rows = sections(path)["gfx"].lower().splitlines()
    assert len(rows) <= 128 and all(re.fullmatch("[0-9a-f]{0,128}", r) for r in rows)
    return [r.ljust(128, "0") for r in rows] + ["0" * 128] * (128 - len(rows))


def references(path: Path) -> list[int]:
    # Evaluate the generated entry and its bundled module rather than depending
    # on names, formatting, or how the compiler chooses to lower references.
    cli(str(path), "-o", "translated.lua")
    output = subprocess.check_output(
        ["lua", "-E", "-e", "printh=print", "translated.lua"], text=True
    )
    return [int(n) for n in output.split()]


def reject(label: str, assets: str, extra: str = "", *, diagnostic: str = "") -> None:
    config(assets, extra=extra)
    before = OUT.read_bytes()
    PLAYER.unlink(missing_ok=True)
    p = subprocess.run(["phase8", "run"], capture_output=True, text=True, timeout=60)
    message = p.stderr + p.stdout
    assert p.returncode != 0 and message and diagnostic in message, (label, message)
    assert OUT.read_bytes() == before and not PLAYER.exists(), (
        f"published failed build: {label}"
    )


def images() -> None:
    HERO_PATH.parent.mkdir()
    # Off-palette red, alpha boundary, opaque black (must not use index 0).
    pixels = Image.new("RGBA", (8, 8), "#000000")
    for x, color in enumerate(
        ((255, 0, 77, 127), (250, 3, 77, 128), (255, 236, 39, 255))
    ):
        pixels.putpixel((x, 0), color)
    pixels.save(HERO_PATH)
    sheet = Image.new("RGB", (35, 23), "white")
    for i, color in enumerate(COLORS):
        x, y = 1 + 16 * (i % 2), 3 + 8 * (i // 2)
        sheet.paste(color, (x, y, x + 16, y + 8))
    sheet.save("sheet.png")
    small = Image.new("RGB", (8, 16), COLORS[0])
    small.paste(COLORS[1], (0, 8, 8, 16))
    small.save("small.png")
    Image.new("RGB", (128, 128), COLORS[0]).save("full.png")


def build_and_run() -> None:
    ENTRY.write_text('local group=require("group")\nprinth(sprites.hero)\ngroup()\n')
    Path("group.lua").write_text(
        "return function()\n"
        + "".join(
            f"printh(sprites.{name}[{i + 1}])\n"
            for name, count in [("tiles", 4), ("small", 2)]
            for i in range(count)
        )
        + "end\n"
    )
    # The second small tile would land at 1 if the later pin were not reserved first.
    config("{" + ",".join((SMALL, asset(str(HERO_PATH), "at=1", "hero"), TILES)) + "}")
    cli("build")
    ids = references(OUT)
    assert ids == [1, 3, 5, 7, 9, 0, 2], ids
    expected = [["0"] * 128 for _ in range(128)]
    patterns = (
        [["08a11111"] + ["1" * 8] * 7]
        + [[c * 16] * 8 for c in "8ace"]
        + [[c * 8] * 8 for c in "8a"]
    )
    occupied: set[tuple[int, int]] = set()
    for start, rows in zip(ids, patterns, strict=True):
        x, y = start % 16 * 8, start // 16 * 8
        assert 0 <= start <= 255 and x + len(rows[0]) <= 128, (start, rows)
        for dy, row in enumerate(rows):
            for dx, color in enumerate(row):
                point = (y + dy, x + dx)
                assert point not in occupied, (
                    f"overlapping allocated sprites at {point}"
                )
                occupied.add(point)
                expected[y + dy][x + dx] = color
    assert gfx(OUT) == ["".join(row) for row in expected], (
        "wrong palette, cropping, tile order or placement"
    )
    first = OUT.read_bytes()
    OUT.unlink()
    cli("run")
    assert PLAYER.read_bytes() == OUT.read_bytes() == first, (
        "run must play the same deterministic cart"
    )


def asset(file: str, fields: str = "", name: str = "extra") -> str:
    return f"{{name='{name}',file='{file}',{fields}}}"


def failures() -> None:
    ENTRY.write_text("printh(1)\n")
    hero = str(HERO_PATH)
    # One cell fewer than this would spuriously reject a full sheet.
    config("{" + asset("full.png", "tile=8") + "}")
    cli("build")
    assert gfx(OUT) == ["8" * 128] * 128
    for label, items in {
        "duplicate name": [HERO, asset("small.png", "at=40", "hero")],
        "capacity": [asset("full.png", "tile=8"), HERO],
        "unknown asset field": [asset(hero, "typo=1")],
        "unknown tile field": [asset("small.png", "tile={8,8,typo=1}")],
        "unaligned image dimensions": [asset("sheet.png")],
        "non-dividing tiles": [asset("small.png", "tile=16")],
        "non-cell tile size": [asset("small.png", "tile=4")],
        "bad crop": [asset("sheet.png", "region={4,0,32,8}")],
        "crosses right edge": [asset("full.png", "at=1")],
        "crosses bottom edge": [asset("small.png", "at=240")],
        "replace without position": [asset(hero, "replace=true")],
        "overlapping rectangles": [asset("small.png", "at=3"), HERO],
        "replace overlaps import": [
            asset("small.png", "at=3"),
            asset(hero, "at=19,replace=true", "later"),
        ],
        "invalid at": [asset(hero, "at=-1")],
        "missing png": [asset("absent.png")],
    }.items():
        reject(label, "{" + ",".join(items) + "}")
    reject("sparse assets", "{[2]=" + HERO + "}")
    reject("keyed assets", "{sprite=" + HERO + "}")


def existing_carts() -> None:
    # A flagged but visually blank cell, an occupied cell, and nonzero bytes
    # in the bottom half of gfx (the shared map) must survive unrelated edits.
    rows = ["0" * 128 for _ in range(65)]
    rows[8] = rows[8][:24] + "f" * 8 + rows[8][32:]  # sprite 19
    rows[64] = "12345678" + rows[64][8:]
    extras = (
        "__gff__\n" + "00" * 7 + "81" + "00" * 120 + "\n" + "00" * 128 + "\n"
        "__map__\n" + "01ea" * 64 + "\n__sfx__\n" + "01" * 84 + "\n"
        "__music__\n00 41424344\n__label__\n" + "0" * 128 + "\n"
    )
    # CRLF in the untouched sections makes accidental reserialization visible.
    extras = extras.replace("\n", "\r\n")
    body = "__gfx__\n" + "\n".join(rows) + "\n" + extras
    ENTRY.write_text("printh(sprites.hero)\n")
    for native in (False, True):
        source = Path("game.p8" if native else "base.p8")
        source.write_text(
            HEADER + ("printh(sprites.hero)\n" if native else "printh(12345)\n") + body
        )
        original = source.read_bytes()
        entry, extra = (
            (source.name, "") if native else ("main.lua", "cartridge='base.p8'")
        )
        if not native:
            for at, label in (
                (7, "flags"),
                (19, "graphics"),
                (129, "blank shared map cell"),
                (1, "map reference"),
                (0x21, "nibble-swapped shared map reference"),
            ):
                reject(
                    label,
                    "{" + asset(str(HERO_PATH), f"at={at}") + "}",
                    extra,
                    diagnostic=f"base sprite {at} is reserved",
                )
        config(
            "{" + asset(str(HERO_PATH), "at=19,replace=true", "hero") + "}",
            entry,
            extra,
        )
        cli("build")
        assert references(OUT) == [19]
        assert source.read_bytes() == original, "modified cartridge input"
        assert OUT.read_bytes().endswith(extras.encode()), (
            f"rewrote sections from {source}"
        )
        expected = gfx(source)
        for dy in range(8):
            row = expected[8 + dy]
            expected[8 + dy] = (
                row[:24] + ("08a11111" if dy == 0 else "1" * 8) + row[32:]
            )
        assert gfx(OUT) == expected, f"replaced unrelated pixels in {source}"


def runtime() -> None:
    """Opt in with PHASE8_ASSET_PICO8=/path/to/pico8."""
    pico = os.environ.get("PHASE8_ASSET_PICO8")
    if not pico:
        return
    ENTRY.write_text(
        "function _init()\n"
        "local n=sprites.hero\n"
        "local x=n%16*8\n"
        "local y=flr(n/16)*8\n"
        'printh(sget(x,y)..":"..sget(x+1,y)..":"..sget(x+2,y)..":"..sget(x+3,y),"pixels.txt")\n'
        "end\n"
    )
    config("{" + HERO + "}")
    cli("build")
    home = Path("../pico-home").resolve()
    home.mkdir()
    env = os.environ | {
        "HOME": str(home),
        "SDL_VIDEODRIVER": "dummy",
        "SDL_AUDIODRIVER": "dummy",
    }
    with Path("../runtime.log").open("w") as stream:
        p = subprocess.Popen(
            [
                pico,
                "-home",
                home,
                "-root_path",
                Path.cwd(),
                "-desktop",
                home,
                "-run",
                OUT,
            ],
            env=env,
            stdout=stream,
            stderr=stream,
        )
        try:
            trace = Path("pixels.txt")
            deadline = time.monotonic() + 15
            while time.monotonic() < deadline and p.poll() is None:
                if trace.exists() and trace.read_text().strip() == "0:8:10:1":
                    return
                time.sleep(0.1)
            raise AssertionError(
                f"PICO-8 pixel probe failed: {Path('../runtime.log').read_text()}"
            )
        finally:
            if p.poll() is None:
                p.terminate()
                try:
                    p.wait(timeout=3)
                except subprocess.TimeoutExpired:
                    p.kill()
                    p.wait()


def active_dev() -> None:
    ENTRY.write_text("printh(sprites.hero)\n")
    config("{" + HERO + "}")
    release = OUT.read_bytes()
    PLAYER.unlink(missing_ok=True)
    log = Path("../dev.log")
    with log.open("w") as stream:
        process = subprocess.Popen(
            ["phase8", "dev"],
            start_new_session=True,
            env=os.environ | {"STAY_OPEN": "1"},
            stdout=stream,
            stderr=stream,
        )
        try:
            for first, prefix in ((True, "08a11111"), (False, "cccccccc")):
                if not first:
                    # No change inside the project: only an external PNG is rewritten.
                    tmp = HERO_PATH.with_name("edit.png")
                    Image.new("RGB", (8, 8), COLORS[2]).save(tmp)
                    tmp.replace(HERO_PATH)
                deadline = time.monotonic() + 30
                while time.monotonic() < deadline:
                    assert process.poll() is None, log.read_text()
                    assert OUT.read_bytes() == release, (
                        "dev replaced release while watching"
                    )
                    if (
                        PLAYER.exists()
                        and "watching" in log.read_text().lower()
                        and gfx(PLAYER)[8][24:32] == prefix
                    ):
                        break
                    time.sleep(0.05)
                else:
                    raise AssertionError(
                        f"no dev cart with {prefix}: {log.read_text()}"
                    )
        finally:
            if process.poll() is None:
                os.killpg(process.pid, signal.SIGTERM)
                process.wait(timeout=10)
    assert OUT.read_bytes() == release


if __name__ == "__main__":
    images()
    build_and_run()
    failures()
    existing_carts()
    runtime()
    active_dev()
    print("Asset CLI integration tests passed.")
