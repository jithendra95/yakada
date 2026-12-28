#!/usr/bin/env python3
"""Cuts four static weights with fewer glyphs from the variable Inter font.

Source: https://github.com/google/fonts/tree/main/ofl/inter (SIL OFL 1.1).
Flutter 3.29 does not map `fontWeight` to a variable font, so the app needs
static files. Glyphs outside these ranges come from the system font.

Run: pip install fonttools
     python3 tool/subset_fonts.py "Inter[opsz,wght].ttf"
"""
import sys
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

OUT = Path(__file__).resolve().parent.parent / "assets/fonts"
WEIGHTS = {"Regular": 400, "Medium": 500, "SemiBold": 600, "Bold": 700}
RANGES = [
    (0x20, 0x7E), (0xA0, 0x24F), (0x2B0, 0x36F),  # Latin and accents
    (0x370, 0x4FF), (0x1E00, 0x1EFF),  # Greek, Cyrillic, more Latin
    (0x2000, 0x22FF),  # punctuation, currency, arrows, maths
]
FEATURES = [
    "kern", "mark", "mkmk", "ccmp", "locl", "calt", "tnum", "case", "sups",
    "subs", "numr", "dnom", "frac", "ordn",
]



def keep_tabular_digits_only(font):
    """Inter also widens the hyphen, which tears words like "warm-up" apart."""
    digits = {font.getBestCmap()[c] for c in range(0x30, 0x3A)}
    table = font["GSUB"].table
    for record in table.FeatureList.FeatureRecord:
        if record.FeatureTag != "tnum":
            continue
        for index in record.Feature.LookupListIndex:
            for part in table.LookupList.Lookup[index].SubTable:
                part = getattr(part, "ExtSubTable", part)
                part.mapping = {
                    k: v for k, v in part.mapping.items() if k in digits
                }


for name, weight in WEIGHTS.items():
    font = instancer.instantiateVariableFont(
        TTFont(sys.argv[1]), {"opsz": 14, "wght": weight}, updateFontNames=True
    )
    options = subset.Options()
    options.layout_features = FEATURES
    options.name_IDs = ["*"]
    options.hinting = False
    keep_tabular_digits_only(font)
    subsetter = subset.Subsetter(options)
    subsetter.populate(unicodes=[c for a, b in RANGES for c in range(a, b + 1)])
    subsetter.subset(font)
    path = OUT / f"Inter-{name}.ttf"
    font.save(path)
    print(path.name, path.stat().st_size)
