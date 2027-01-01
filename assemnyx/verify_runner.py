"""Compare firmware to run_all.py without executing Pico code."""

import ast, json, sys
from pathlib import Path
from onyxasm import assemble

root = Path(__file__).resolve().parent
tree = ast.parse(Path(sys.argv[1]).read_text(encoding="utf-8-sig"))
arrays = {
    x.targets[0].id: ast.literal_eval(x.value)
    for x in tree.body
    if isinstance(x, ast.Assign)
    and isinstance(x.targets[0], ast.Name)
    and x.targets[0].id in ("WM", "WT", "RM", "RT", "DELAY_INDEX", "ECHO")
}


def verify(name, words):
    got = assemble((root / "examples" / (name + ".onyx")).read_text())
    if got != list(words):
        raise ValueError(name + " firmware mismatch")
    print("PASS", name, len(got), "words")


def seq(t, d=0):
    if isinstance(t, ast.Name) and t.id == "d":
        return d
    if isinstance(t, ast.List):
        return [seq(v, d) for v in t.elts]
    if isinstance(t, ast.BinOp):
        if isinstance(t.op, ast.Add):
            return seq(t.left, d) + seq(t.right, d)
        if isinstance(t.op, ast.Mult):
            return seq(t.left, d) * seq(t.right, d)
    return ast.literal_eval(t)


def calls(fn, name):
    node = next(x for x in tree.body if isinstance(x, ast.FunctionDef) and x.name == fn)
    return [
        x.args
        for x in ast.walk(node)
        if isinstance(x, ast.Call)
        and isinstance(x.func, ast.Name)
        and x.func.id == name
    ]


for name, t in zip(["uart_tx", "uart_rx"], calls("uart", "start")[0][:2]):
    verify(name, seq(t))
for rate in (1, 2, 3, 5):
    verify(f"spi_{rate}mhz", seq(calls("spi", "start")[0][0], 30 // rate - 1))
for key, name in zip(
    ("WM", "WT", "RM", "RT"),
    ("write_controller", "write_target", "read_controller", "read_target"),
):
    verify("i2c_" + name, arrays[key])
rt = arrays["RT"][:]
rt[arrays["DELAY_INDEX"]] = 1799
verify("i2c_stretch_target", rt)
verify("echo", arrays["ECHO"])
verify(
    "blink",
    seq(
        next(
            a[0]
            for a in calls("main", "start")
            if isinstance(a[0], ast.List) and len(a[0].elts) == 7
        )
    ),
)
for args in calls("events", "load"):
    verify("request" if seq(args[0]) == 0 else "ack", seq(args[1]))
