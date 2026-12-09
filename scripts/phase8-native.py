"""Shrinko8 script. Edit original source bytes, not pretty-printed syntax."""

from pathlib import Path

from pico_parse import NodeType, parse
from pico_srcdefs import Source
from pico_tokenize import VarKind, tokenize


def ungroup(node):
    while node.type == NodeType.group:
        node = node.child
    return node


def outer_group(node):
    while node.parent and node.parent.type == NodeType.group:
        node = node.parent
    return node


def fail(node, message):
    loc = node.source.get_location(node.idx)
    raise SystemExit(f"{loc.path}:{loc.line + 1}:{loc.col + 1}: error: {message}")


def free_namespace(node, namespaces):
    return (
        node.type == NodeType.var
        and node.name in namespaces
        and node.kind == VarKind.global_
        and node.env_var.scope.depth == -1  # not inside a user-declared _ENV
    )


def preprocess_main(*, args, **_):
    label, path, inventory = args.script_args
    # The parser treats high bytes as identifier characters. A one-to-one
    # mapping keeps offsets valid for UTF-8, P8SCII, and mixed source files.
    text = Path(path).read_bytes().decode("latin-1")
    source = Source(label, text)
    tokens, errors = tokenize(source)
    if not errors:
        root, errors = parse(source, tokens)
    if errors:
        raise SystemExit("\n".join(map(str, errors)))
    namespaces: dict[str, dict[str, str]] = {}
    for line in Path(inventory).read_text().splitlines():
        namespace, name, value = line.split()
        namespaces.setdefault(namespace, {})[name] = value
    # Match the compiler: a top-level assignment declares a game-owned global.
    for stmt in root.stmts:
        if stmt.type == NodeType.assign:
            targets = stmt.targets
        elif stmt.type == NodeType.function and stmt.target:
            targets = [stmt.target]
        else:
            continue
        for target in targets:
            if free_namespace(target, namespaces):
                del namespaces[target.name]

    edits = []

    def visit(node):
        if not free_namespace(node, namespaces):
            return
        ns = node.name
        ids = namespaces[ns]
        base = outer_group(node)
        expr = base.parent
        if expr.type not in (NodeType.member, NodeType.index) or expr.child is not base:
            fail(node, f"{ns} is a namespace, not a value")
        key = ungroup(expr.key)
        if expr.type == NodeType.member:
            name = key.name
        elif key.type == NodeType.const and isinstance(key.token.parsed_value, str):
            name = key.token.parsed_value
        else:
            field = "button" if ns == "button" else "field"
            fail(key, f"{ns} requires a static {field} name")
        if name not in ids:
            label = "named button" if ns == "button" else "screen field"
            fail(key, f"unknown {label}: {name}")
        if expr.assignment:
            fail(key, f"cannot write a {ns} constant")
        value = outer_group(expr)
        parent = value.parent
        if (parent.type == NodeType.call and parent.func is value) or (
            parent.type in (NodeType.member, NodeType.index) and parent.child is value
        ):
            fail(key, f"a {ns} constant is a number, not a table or function")
        # Drop only syntax tokens, keeping all interleaved comments/whitespace.
        # Avoid merging adjacent tokens (e.g. return(button).x or x..button.x).
        parts = expr.get_tokens()
        before, after = (
            text[expr.idx - 1 : expr.idx],
            text[expr.endidx : expr.endidx + 1],
        )
        prefix = " " if before and (before.isalnum() or before in "_.") else ""
        suffix = " " if after and (after.isalnum() or after in "_.") else ""
        replacements = [""] * len(parts)
        replacements[0] = prefix + ids[name]
        replacements[-1] = suffix
        edits.extend((t.idx, t.endidx, value) for t, value in zip(parts, replacements))

    root.traverse_nodes(visit)
    if edits:
        pieces, start = [], 0
        for left, right, replacement in sorted(edits):
            pieces.extend((text[start:left], replacement))
            start = right
        pieces.append(text[start:])
        Path(path).write_bytes("".join(pieces).encode("latin-1"))
