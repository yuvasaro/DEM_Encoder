#!/usr/bin/env python3
"""Regenerate DESIGNrev layerprops for GF22FDX-EXT 9M_2Mx_5Cx_1Jx_1Ox_LB.

Sources (merged):
  1) Innovus edi2gds_colored.layermap  — BEOL / mask names (M1_E1, …)
  2) Calibre 22fdsoi.layers.cal + cmos22_gds_layers.drc.cal — FEOL / fill / DP
  3) Calibre TEXTTYPE maps (e.g. 4.20 -> NW_NET) — cosmetic labels in DESIGNrev
"""
from __future__ import print_function

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent
OUT = ROOT / "22FDSOI_9M_2Mx_5Cx_1Jx_1Ox_LB_designrev.layerprops"

INNOVUS_MAP = Path(
    "/tools/tools2/pdk/globalfoundry/22FDX-EXT/V1.0_4.1/PlaceRoute/Innovus/Techfiles/"
    "9M_2Mx_5Cx_1Jx_1Ox_LB/22FDSOI_9M_2Mx_5Cx_1Jx_1Ox_LB_edi2gds_colored.layermap"
)
CALIBRE_LAYER_FILES = [
    Path("/tools/tools2/pdk/globalfoundry/22FDX-EXT/V1.0_4.1/LVS/Calibre/Include/22fdsoi.layers.cal"),
    Path("/tools/tools2/pdk/globalfoundry/22FDX-EXT/V1.0_4.1/DRC/Calibre/Include/cmos22_gds_layers.drc.cal"),
]

palette = [
    ("blue", "speckle"), ("cyan", "light_speckle"), ("red", "diagonal_1"),
    ("green", "diagonal_2"), ("magenta", "brick"), ("orange", "circles"),
    ("yellow", "wave"), ("purple", "speckle"), ("brown", "solid"),
    ("gray", "clear"), ("lime", "speckle"), ("pink", "light_speckle"),
    ("turquoise", "diagonal_1"), ("gold", "brick"), ("violet", "circles"),
    ("coral", "wave"),
]

# (gds, dtype) -> (priority, name, family_key)
# lower priority wins
entries = {}


def set_entry(gds, dtype, name, priority, family):
    name = re.sub(r"[^A-Za-z0-9_]+", "_", name)
    if not name:
        return
    key = (int(gds), int(dtype))
    cur = entries.get(key)
    if cur is None or priority < cur[0]:
        entries[key] = (priority, name, family)


def parse_innovus():
    for line in INNOVUS_MAP.read_text().splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        parts = line.split()
        if len(parts) < 4:
            continue
        edi_name, edi_type, gds, dtype = parts[0], parts[1], parts[2], parts[3]
        try:
            gds_i, dtype_i = int(gds), int(dtype)
        except ValueError:
            continue
        m = re.search(r"MASK:(\d+)", edi_type)
        mask = m.group(1) if m else None
        base = edi_type.split(":")[0]
        if mask:
            if base in ("FILL", "VIAFILL", "FILLOPC"):
                name = "{}_{}_E{}".format(edi_name, base, mask)
            else:
                name = "{}_E{}".format(edi_name, mask)
        elif base in ("FILL", "VIAFILL", "FILLOPC", "BLOCKAGEFILL", "LEFOBS"):
            name = "{}_{}".format(edi_name, base)
        else:
            name = edi_name
        if edi_type.startswith("NET"):
            pr = 10
        elif edi_type.startswith("SPNET"):
            pr = 12
        elif edi_type.startswith("PIN"):
            pr = 20
        elif "VIA" in edi_type and "FILL" not in edi_type:
            pr = 25
        elif "FILL" in edi_type:
            pr = 40
        else:
            pr = 50
        # Prefer Innovus BEOL names over Calibre aliases when both exist.
        set_entry(gds_i, dtype_i, name, pr, edi_name)


def parse_calibre():
    # LAYER NAME <id> LAYER MAP <gds> DATATYPE==<dt> ...
    pat_a = re.compile(
        r"LAYER\s+(\w+)\s+\d+\s+LAYER\s+MAP\s+(\d+)\s+DATATYPE\s*==\s*(\d+)",
        re.I,
    )
    # LAYER NAME <id> LAYER MAP <gds> TEXTTYPE==<tt> ...  (net/pin labels)
    pat_text_a = re.compile(
        r"LAYER\s+(\w+)\s+\d+\s+LAYER\s+MAP\s+(\d+)\s+TEXTTYPE\s*==\s*(\d+)",
        re.I,
    )
    # LAYER NAME <id>\n LAYER MAP gds DATATYPE == dt id
    # and: LAYER MAP gds DATATYPE == dt id   with prior LAYER name
    pat_map = re.compile(
        r"LAYER\s+MAP\s+(\d+)\s+DATATYPE\s*==\s*(\d+)\s+(\d+)",
        re.I,
    )
    pat_map_text = re.compile(
        r"LAYER\s+MAP\s+(\d+)\s+TEXTTYPE\s*==\s*(\d+)\s+(\d+)",
        re.I,
    )
    pat_layer = re.compile(r"^LAYER\s+(\w+)\s+(\d+)\s*$", re.I)

    for path in CALIBRE_LAYER_FILES:
        if not path.is_file():
            continue
        text = path.read_text(errors="ignore")
        for m in pat_a.finditer(text):
            name, gds, dt = m.group(1), int(m.group(2)), int(m.group(3))
            # Calibre FEOL/fill: use after Innovus unless Innovus missing.
            set_entry(gds, dt, name, 60, name)
        for m in pat_text_a.finditer(text):
            name, gds, tt = m.group(1), int(m.group(2)), int(m.group(3))
            # TEXTTYPE shares layer.N display id with DATATYPE in DESIGNrev.
            # Prefer real geometry DATATYPE names when both exist (pr 60 < 80).
            set_entry(gds, tt, name, 80, name)

        # Pair consecutive LAYER name / LAYER MAP lines (gds_layers style)
        id_to_name = {}
        pending_name = None
        for line in text.splitlines():
            s = line.strip()
            m = pat_layer.match(s)
            if m:
                pending_name = m.group(1)
                id_to_name[int(m.group(2))] = m.group(1)
                continue
            m = pat_map.search(s)
            if m:
                gds, dt, lid = int(m.group(1)), int(m.group(2)), int(m.group(3))
                name = id_to_name.get(lid, pending_name)
                if name:
                    set_entry(gds, dt, name, 60, name)
                continue
            m = pat_map_text.search(s)
            if m:
                gds, tt, lid = int(m.group(1)), int(m.group(2)), int(m.group(3))
                name = id_to_name.get(lid, pending_name)
                if name:
                    set_entry(gds, tt, name, 80, name)


def main():
    parse_calibre()
    parse_innovus()  # Innovus overwrites BEOL with better priority

    # Manual aliases for screenshot leftovers / nearby datatypes
    extras = {
        (62, 10): ("SXCUT", "WVR"),  # near SXCUT_PIN 62.11; keep if present in GDS
    }
    for (g, d), (name, fam) in extras.items():
        if (g, d) not in entries:
            set_entry(g, d, name, 70, fam)

    fam_style = {}
    idx = 0
    for key in sorted(entries, key=lambda k: (entries[k][2], k[0], k[1])):
        fam = entries[key][2]
        if fam not in fam_style:
            fam_style[fam] = palette[idx % len(palette)]
            idx += 1

    lines = [
        "# Calibre DESIGNrev layerprops for GF22FDX-EXT 9M_2Mx_5Cx_1Jx_1Ox_LB",
        "# Merged from:",
        "#   - Innovus edi2gds_colored.layermap (BEOL / mask)",
        "#   - Calibre 22fdsoi.layers.cal + cmos22_gds_layers.drc.cal (FEOL / fill)",
        "#   - Calibre TEXTTYPE maps (labels; e.g. 4.20 -> NW_NET)",
        "# Format: layer[.datatype|texttype] color fill name visibility width",
        "# Regenerate: python3 scripts_gen_designrev_layerprops.py",
        "#",
        "# calibredrv -dl 22FDSOI_9M_2Mx_5Cx_1Jx_1Ox_LB_designrev.layerprops <gds> \\",
        "#   -rve -drc <results.ascii>",
        "",
    ]
    for (gds_i, dtype_i) in sorted(entries):
        pr, name, fam = entries[(gds_i, dtype_i)]
        color, fill = fam_style[fam]
        if any(x in name for x in ("FILL", "FILLOPC", "BLOCKAGE", "LEFOBS", "CFILL")):
            fill = "clear"
        lid = "{}.{}".format(gds_i, dtype_i) if dtype_i != 0 else str(gds_i)
        lines.append("{} {} {} {} 1 1".format(lid, color, fill, name))
        if dtype_i == 0:
            lines.append("{}.0 {} {} {} 1 1".format(gds_i, color, fill, name))

    OUT.write_text("\n".join(lines) + "\n")
    print("wrote {} ({} unique layer.datatype)".format(OUT, len(entries)))


if __name__ == "__main__":
    main()
