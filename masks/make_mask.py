"""Build an expert mask from counts of your own use.

usage: python make_mask.py PATH_TO_ncx_gguf_prior.hpp OUT.txt LIMIT COUNTS.txt [COUNTS.txt ...]
LIMIT is the largest share of routing weight any one kind of use may lose per layer. experts-off.txt was made with 0.03:
python make_mask.py C:/strata-src/engine/src/nemochonk/ncx/ncx_gguf_prior.hpp experts-off.txt 0.03 counts-code.txt counts-german.txt counts-general.txt

COUNTS files are written by the engine with NCX_EXPERT_STATS=file ("layer expert uses weight").
An expert is dropped only if it is rare in every counts file and in the ranking shipped with Strata.
"""
import re
import sys
from pathlib import Path

LAYERS, EXPERTS = 28, 512


def shipped(path):
    text = Path(path).read_text(encoding="utf-8")
    values = [int(x) for x in re.findall(r"\d+", text.split("kNemoChonkPriorExperts] = {")[1].split("}")[0])]
    assert len(values) == LAYERS * EXPERTS, "unexpected ranking size"
    return values


def counted(path):
    out = [0] * (LAYERS * EXPERTS)
    for line in Path(path).read_text(encoding="utf-8").splitlines():
        layer, expert, _, weight = map(int, line.split())
        out[layer * EXPERTS + expert] = weight
    return out


def main():
    prior, out, limit, *counts = sys.argv[1:]
    sets = [counted(c) for c in counts] + [shipped(prior)]
    lines = []
    for layer in range(LAYERS):
        rows = [s[layer * EXPERTS:(layer + 1) * EXPERTS] for s in sets]
        shares = [[x / sum(row) for x in row] for row in rows]
        lost = [0.0] * len(sets)
        for e in sorted(range(EXPERTS), key=lambda e: max(s[e] for s in shares)):
            if any(gone + s[e] > float(limit) for gone, s in zip(lost, shares)):
                break
            lost = [gone + s[e] for gone, s in zip(lost, shares)]
            lines.append(f"{layer} {e}")
    Path(out).write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
    print(f"{len(lines)} of {LAYERS * EXPERTS} experts off ({len(lines) / LAYERS / EXPERTS:.0%})")


if __name__ == "__main__":
    main()
