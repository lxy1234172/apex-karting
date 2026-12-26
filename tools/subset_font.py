"""Rebuild the two Noto Sans SC subsets using fonttools[woff] and a local upstream font."""
import pathlib
import sys
from fontTools import subset
from fontTools.ttLib import TTFont

root = pathlib.Path(__file__).resolve().parents[1]
latin = set(range(32, 127)) | set(map(ord, "°·–—←↑→↓↗Δ×−…"))
strings = "".join(f.read_text() for f in (root / "scripts").rglob("*.gd"))
characters = latin | {ord(c) for c in strings if ord(c) > 127}
for target, selected in [("assets/fonts/KartUI.ttf", characters), ("web/display.woff2", latin)]:
    font = TTFont(sys.argv[1])
    options = subset.Options()
    options.name_IDs += [13, 14]
    sub = subset.Subsetter(options=options)
    sub.populate(unicodes=selected)
    sub.subset(font)
    if target.endswith("woff2"):
        font.flavor = "woff2"
    font.save(root / target)
    print(target, len(font.getBestCmap()), "characters")
