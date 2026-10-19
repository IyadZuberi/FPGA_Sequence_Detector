"""Draws the waveform figures in docs/images from a GHDL VCD file of tb_sequence_detector.

    cd build
    ghdl --elab-run --std=08 tb_sequence_detector --vcd=top.vcd
    python ../scripts/make_waveforms.py top.vcd ../docs/images

Needs matplotlib. The slow clock in the testbench is much faster than on the board (the time
axis is simulation time), but every signal behaves the same way.
"""
import re
import sys

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

# (name in the VCD, label, bus?) in the order they are drawn
SIGNALS = [
    ("btnc", "BTNC init", False),
    ("btnu", "BTNU (1)", False),
    ("btnd", "BTND (2)", False),
    ("btnl", "BTNL (3)", False),
    ("btnr", "BTNR (4)", False),
    ("symbol_valid", "symbol_valid", False),
    ("count_reg", "symbols counted", True),
    ("match_found", "match_found", False),
    ("locked", "locked", False),
    ("led[7:0]", "LED[7:0]", True),
]


def parse(path):
    """Returns {name: [(time_ns, value), ...]} using the first signal of each name."""
    ids, changes = {}, {}
    with open(path) as f:
        text = f.read()
    unit = re.search(r"\$timescale\s+(\d+)\s*(\w+)", text)
    if unit is None:
        raise SystemExit("no timescale in the VCD file")
    scale = int(unit.group(1)) * {"fs": 1e-6, "ps": 1e-3, "ns": 1.0}[unit.group(2)]
    for m in re.finditer(r"\$var\s+\w+\s+(\d+)\s+(\S+)\s+(.+?)\s+\$end", text):
        width, code, name = int(m.group(1)), m.group(2), m.group(3)
        ids.setdefault(name, (code, width))
    wanted = {code: name for name, (code, _) in ids.items() if name in {s[0] for s in SIGNALS}}
    now = 0.0
    body = text[text.index("$enddefinitions"):]
    for line in body.splitlines()[1:]:
        line = line.strip()
        if not line or line.startswith("$"):
            continue
        if line[0] == "#":
            now = int(line[1:]) * scale
        elif line[0] in "01xzXZ":
            code = line[1:]
            if code in wanted:
                changes.setdefault(wanted[code], []).append((now, line[0]))
        elif line[0] == "b":
            value, code = line[1:].split()
            if code in wanted:
                changes.setdefault(wanted[code], []).append((now, value))
    return changes


def value_at(series, t):
    last = series[0][1]
    for time, value in series:
        if time > t:
            break
        last = value
    return last


def draw(changes, t0, t1, title, path):
    fig, axes = plt.subplots(len(SIGNALS), 1, figsize=(11, 6.2), sharex=True)
    for ax, (name, label, bus) in zip(axes, SIGNALS):
        series = changes.get(name, [(0, "0")])
        points = [(t0, value_at(series, t0))] + [(t, v) for t, v in series if t0 < t < t1]
        points.append((t1, points[-1][1]))
        if not bus:
            xs, ys = [], []
            for (t, v), nxt in zip(points, points[1:] + [(t1, None)]):
                level = 1 if v == "1" else 0
                xs += [t, nxt[0]]
                ys += [level, level]
            ax.step(xs, ys, where="post", color="#1f6feb", linewidth=1.4)
            ax.set_ylim(-0.3, 1.3)
            ax.set_yticks([])
        else:
            for (t, v), nxt in zip(points, points[1:] + [(t1, None)]):
                end = nxt[0]
                ax.plot([t, end], [0, 0], color="#8b949e", linewidth=0)
                ax.axvspan(t, end, ymin=0.15, ymax=0.85, color="#dbe9ff", ec="#1f6feb", lw=0.8)
                text = str(int(v, 2)) if name == "count_reg" else v.zfill(8)
                if end - t > (t1 - t0) * 0.06:
                    ax.text((t + end) / 2, 0.5, text, ha="center", va="center", fontsize=8,
                            transform=ax.get_xaxis_transform())
            ax.set_ylim(0, 1)
            ax.set_yticks([])
        ax.set_ylabel(label, rotation=0, ha="right", va="center", fontsize=9)
        for side in ("top", "right"):
            ax.spines[side].set_visible(False)
    axes[-1].set_xlim(t0, t1)
    axes[-1].set_xlabel("simulation time (ns)")
    fig.suptitle(title, fontsize=12, x=0.12, ha="left")
    fig.tight_layout()
    fig.savefig(path, dpi=130)
    plt.close(fig)


def first_rise(series, signal="1"):
    for t, v in series:
        if v == signal:
            return t
    raise SystemExit("event not found in the VCD")


def main(vcd, out):
    changes = parse(vcd)
    match_t = first_rise(changes["match_found"])
    lock_t = first_rise(changes["locked"])
    draw(changes, match_t - 1500, match_t + 500, "Entering 4 2 2 3 1: match_found latches and the LEDs flash",
         f"{out}/wave_match.png")
    draw(changes, lock_t - 2600, lock_t + 500, "Ten symbols without a match: locked latches and the LEDs show 10101010",
         f"{out}/wave_lock.png")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
