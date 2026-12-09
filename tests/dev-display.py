#!/usr/bin/env -S uv run --no-project --python >=3.13 --script
"""Run directly to check phase8-dev's terminal and redirected stderr output."""

import errno
import fcntl
import os
import pty
import re
import select
import signal
import subprocess
import termios
import time
from pathlib import Path
from tempfile import TemporaryDirectory

REPO = Path(__file__).resolve().parents[1]
BUILT = rb"Built main\.pico\.lua +\d+/8192 tokens"
SGR = re.compile(rb"\x1b\[([0-9;]*)m")
ERROR = b"main.pico.lua:2: invalid edit\n  expected a value"
WARNING = b"main.pico.lua:1: warning\n  check this value"
PLAYER_OUT = b"player: loaded cartridge"
PLAYER_ERR = b"player: runtime error"


def screen(raw: bytes) -> list[bytes]:
    """Replay only the permitted terminal operations, not arbitrary ANSI."""
    data = SGR.sub(b"", raw).replace(b"\r\n", b"\n")
    rows = []
    for line in data.split(b"\n"):
        row = bytearray()
        column = 0
        for part in re.split(rb"(\r|\x1b\[2K)", line):
            if part == b"\r":
                column = 0
            elif part == b"\x1b[2K":
                row.clear()
            else:
                assert b"\x1b" not in part, f"Unexpected terminal control: {part!r}"
                row.extend(b" " * max(0, column - len(row)))
                row[column : column + len(part)] = part
                column += len(part)
        rows.append(bytes(row).rstrip())
    return rows


def colored(data: bytes, text: bytes, color: int) -> bool:
    foreground = 0
    for part in re.split(rb"(\x1b\[[\d;]*m)", data):
        if sgr := SGR.fullmatch(part):
            for code in sgr[1].split(b";"):
                n = int(code or b"0")
                if n == 0 or 30 <= n <= 39 or 90 <= n <= 97:
                    foreground = n
        elif re.search(text, part) and foreground in (color, color + 60):
            return True
    return False


def control_terminal() -> None:
    signal.signal(signal.SIGINT, signal.SIG_DFL)
    signal.signal(signal.SIGTERM, signal.SIG_DFL)
    fcntl.ioctl(0, termios.TIOCSCTTY, 0)
    os.tcsetpgrp(0, os.getpgrp())


def run(
    work: Path, *, term: str, no_color: bool = False, redirect: bool = False
) -> None:
    project = work / "project"
    source = project / "main.pico.lua"

    def save(text: str) -> None:
        edit = work / "edit"
        edit.write_text(text + "\n")
        edit.replace(source)

    save("print(1)")
    env = dict(
        os.environ,
        PHASE8_PLAYER=str(work / "player"),
        TERM=term,
        PATH=f"{work}:{REPO / 'scripts'}:{os.environ['PATH']}",
        TMPDIR=str(work),
    )
    env.pop("NO_COLOR", None)
    if no_color:
        env["NO_COLOR"] = "1"
    master, slave = pty.openpty()
    termios.tcsetwinsize(slave, (40, 160))
    attrs = termios.tcgetattr(slave)
    attrs[3] &= ~termios.ECHO  # Ctrl-C itself must not supply a trailing newline.
    termios.tcsetattr(slave, termios.TCSANOW, attrs)
    proc = subprocess.Popen(
        [REPO / "bin/phase8-dev"],
        cwd=project,
        env=env,
        stdin=slave,
        stdout=slave,
        stderr=subprocess.PIPE if redirect else slave,
        start_new_session=True,
        preexec_fn=control_terminal,
    )
    os.close(slave)
    output = proc.stderr.fileno() if proc.stderr else master
    log = b""
    cursor = 0

    def receive(timeout: float) -> bytes:
        assert select.select([output], [], [], timeout)[0], f"Output timed out: {log!r}"
        try:
            return os.read(output, 65536)
        except OSError as ex:
            if ex.errno != errno.EIO:  # Linux PTY EOF
                raise
            return b""

    def await_text(pattern: bytes) -> None:
        nonlocal log, cursor
        deadline = time.monotonic() + 20
        while not (match := re.search(pattern, SGR.sub(b"", log)[cursor:])):
            chunk = receive(max(0, deadline - time.monotonic()))
            assert chunk, f"Watcher exited before {pattern!r}: {log!r}"
            log += chunk
        cursor += match.end()

    try:
        await_text(rb"Watching [^\r\n]+")
        await_text(BUILT)
        interactive = not redirect and term != "dumb"
        if interactive:
            for n in (2, 3):
                save(f"print({n})")
                await_text(BUILT)
            rows = screen(log)
            statuses = [r for r in rows if b"Built" in r]
            assert len(statuses) == 1 and re.fullmatch(BUILT, statuses[0]), rows
            assert len(rows) <= 3, rows  # startup, reusable status, optional newline

        save("-- broken")
        await_text(rb"Build failed")
        save("-- warning\nprint(4)")
        await_text(BUILT)
        if interactive and not no_color:
            # Signal the already running player *after* the status was drawn.
            (work / "speak").touch()
            await_text(PLAYER_OUT)
            await_text(PLAYER_ERR)
        save("print(5)")
        await_text(BUILT)
        os.write(master, b"\x03")
        # Drain the terminal before wait(): Darwin drains pending terminal
        # output when a session leader exits.
        while chunk := receive(8):
            log += chunk
        assert proc.wait(timeout=8) in (0, 130)
        assert SGR.sub(b"", log).endswith(b"\n"), log
        if not interactive:
            plain = log if redirect else log.replace(b"\r\n", b"\n")
            assert b"\r" not in plain and b"\x1b" not in plain, log
            assert (
                sum(bool(re.fullmatch(BUILT, row)) for row in plain.splitlines()) == 3
            ), log
        if no_color:
            assert not SGR.search(log), log
        if interactive and not no_color:
            assert colored(log, rb"Built", 32) and colored(log, rb"Build failed", 31), (
                log
            )
        visible = b"\n".join(screen(log))
        assert ERROR in visible and WARNING in visible, visible
        if interactive and not no_color:
            assert PLAYER_OUT in visible and PLAYER_ERR in visible, visible
    finally:
        os.close(master)
        if proc.poll() is None:
            proc.terminate()
            try:
                proc.wait(timeout=5)
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.wait()
        if proc.stderr:
            proc.stderr.close()
        (work / "speak").unlink(missing_ok=True)


def main() -> None:
    with TemporaryDirectory() as directory:
        work = Path(directory).resolve()
        (work / "phase8").symlink_to(REPO / "dist/phase8.lua")
        project = work / "project"
        project.mkdir()
        (project / "phase8.config.lua").write_text(
            'return {entry="main.pico.lua", processor="../processor"}\n'
        )
        processor = work / "processor"
        processor.write_text(f"""#!/bin/sh
if grep -q broken "$1"; then echo '{ERROR.decode()}' >&2; exit 1; fi
if grep -q warning "$1"; then echo '{WARNING.decode()}' >&2; fi
exec cp "$1" "$2"
""")
        player = work / "player"
        player.write_text(f"""#!/bin/sh
if grep -q warning "$1"; then
    while [ ! -f "${{0%/*}}/speak" ]; do sleep .05; done
    echo '{PLAYER_OUT.decode()}'
    echo '{PLAYER_ERR.decode()}' >&2
fi
exec sleep 120
""")
        for path in (processor, player):
            path.chmod(0o755)
        run(work, term="xterm-256color")
        run(work, term="xterm-256color", no_color=True)
        run(work, term="dumb")
        run(work, term="xterm-256color", redirect=True)
    print("dev display passed")


if __name__ == "__main__":
    main()
