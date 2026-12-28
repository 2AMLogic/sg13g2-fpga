#!/usr/bin/env python3
"""Negative controls for the supply check on a routed stream (issues #234,
#238; first written for the loader, run on the tile by layout/erc-control.sh):
scratch copies of a routed stream with supply straps removed, on which `klt
erc` with the design's requests/erc-spec.json must (or, for one strap, need
not) report a split supply.

The loader PDN is the tile's recipe: a Metal1 followpin rail on every row
boundary, TopMetal1 straps across the height, TopMetal2 straps across the
width, each pair joined by a via stack. It is a mesh, so removing one strap
strands nothing -- every rail still reaches the other straps of its net and
ERC stays clean -- which is why the control that must fail removes every
supply conductor that crosses one line through the die:

  --cut X_UM       within a 1 um wide vertical strip at x = X_UM, removes the
                   strip's part of every Metal1 followpin rail (and of the
                   cell supply pins and PDN pads lying on a rail there) and of
                   every TopMetal2 strap crossing it. TopMetal1 straps are
                   not touched: X_UM must lie between two of them. West and
                   east of the strip then share no supply conductor, so VDD
                   and VSS each split into a west and an east island.
  --remove-strap NET --index K
                   removes the K-th (from the west, 0-based) TopMetal1 strap
                   of supply NET with the via cuts that touched it: the
                   redundancy case only where NET has another strap to
                   carry its rails (layout/erc-control.sh measures which).

Run under the pinned KLayout engine:
  uvx --from klayout==0.30.12 python layout/loader/erc-negative-control.py \
      <record>/cfg_loader.gds /tmp/loader-cut.gds --cut 150.0
The output is scratch: never commit it as the loader.
"""
import argparse

import klayout.db as kdb

M1, TV1, TM1, TV2, TM2, LABEL = (8, 0), (125, 0), (126, 0), (133, 0), (134, 0), (134, 25)
STRIP_UM = 1.0
RAIL_UM, STRAP_UM, TOL_UM = 0.44, 2.2, 0.01

ap = argparse.ArgumentParser()
ap.add_argument("gds_in")
ap.add_argument("gds_out")
ap.add_argument("--cut", type=float, nargs="?", const=-1.0, default=None, dest="cut_x_um",
                help="x of the strip in um; bare --cut takes the midpoint between the two middle TopMetal1 straps")
ap.add_argument("--remove-strap", choices=("VDD", "VSS"), dest="strap_net")
ap.add_argument("--label-west", action="store_true",
                help="with --cut: first put a VDD and a VSS label on each supply's straps at the west end "
                     "(134/25), so both halves of a cut supply carry the net's name")
ap.add_argument("--index", type=int, default=0, help="which strap of NET, from the west (0-based)")
a = ap.parse_args()
if (a.cut_x_um is None) == (a.strap_net is None):
    raise SystemExit("give exactly one of --cut X_UM or --remove-strap NET")

ly = kdb.Layout()
ly.read(a.gds_in)
top = ly.top_cell()
top.flatten(True)
dbu = ly.dbu
top_cell_name = top.name


def region(layer):
    return kdb.Region(top.shapes(ly.find_layer(*layer)))


def texts_on(layer):
    li = ly.find_layer(*layer)
    return [s for s in top.shapes(li).each() if s.is_text()]


def replace(layer, reg):
    """Rewrite layer with reg, keeping its texts."""
    li = ly.find_layer(*layer)
    keep = texts_on(layer)
    top.shapes(li).clear()
    top.shapes(li).insert(reg)
    for s in keep:
        top.shapes(li).insert(s)


def dbox(p):
    """The micron bbox of a shape (Region.each() yields integer-unit shapes)."""
    return p.bbox().to_dtype(ly.dbu)


def boxes(reg, pred):
    """The whole box shapes of reg whose micron bbox satisfies pred."""
    out = kdb.Region()
    for p in reg.each():
        if p.is_box() and pred(dbox(p)):
            out.insert(p)
    return out


def um2(reg):
    return reg.area() * dbu * dbu


def rail_labels():
    """How many Metal1 followpin rails the cells' own supply pin labels (8/25)
    name, per supply. A rail with no supply label, or with both, is unnamed: a
    probe that reads names from 8/25 cannot say which supply it lost."""
    li = ly.find_layer(8, 25)
    texts = [] if li is None else [(s.text.string, s.text.trans.disp.to_dtype(dbu))
                                   for s in top.shapes(li).each() if s.is_text()]
    rails = boxes(region(M1), lambda d: abs(d.height() - RAIL_UM) < TOL_UM and d.width() > 20.0)
    count = {"VDD": 0, "VSS": 0, "unnamed": 0}
    for p in rails.each():
        d = dbox(p)
        names = {t for t, pt in texts if t in ("VDD", "VSS") and d.contains(pt)}
        count[names.pop() if len(names) == 1 else "unnamed"] += 1
    return count


report = {}
if a.cut_x_um is not None:
    if a.cut_x_um < 0:
        xs = sorted({dbox(p).center().x for p in boxes(region(TM1), lambda d: d.height() > 100.0).each()})
        if len(xs) < 2:
            raise SystemExit(f"{len(xs)} TopMetal1 straps found; no line between two")
        a.cut_x_um = (xs[len(xs) // 2 - 1] + xs[len(xs) // 2]) / 2
    x, bb = a.cut_x_um, top.bbox().to_dtype(ly.dbu)
    strip = kdb.Region(kdb.DBox(x - STRIP_UM / 2, bb.bottom - 1.0, x + STRIP_UM / 2, bb.top + 1.0).to_itype(dbu))
    m1, tm1, tm2 = region(M1), region(TM1), region(TM2)
    if not (tm1 & strip).is_empty():
        raise SystemExit(f"a TopMetal1 strap lies at x = {x} um; choose the line between two")
    crossing = lambda d: d.left < x - STRIP_UM / 2 and d.right > x + STRIP_UM / 2  # noqa: E731
    rails = boxes(m1, lambda d: crossing(d) and abs(d.height() - RAIL_UM) < TOL_UM and d.width() > 20.0)
    straps = boxes(tm2, lambda d: crossing(d) and abs(d.height() - STRAP_UM) < TOL_UM and d.width() > 20.0)
    if rails.is_empty() or straps.is_empty():
        raise SystemExit(f"at x = {x} um: {rails.count()} rails, {straps.count()} TopMetal2 straps cross; nothing to cut")
    # Every Metal1 shape on a rail band that reaches into the strip: the rail,
    # the cell supply pins drawn on it, the PDN connect pads. A signal shape
    # cannot touch a rail there without shorting the supply.
    on_rail = m1.interacting(rails)
    cut_m1 = kdb.Region()
    for p in on_rail.each():
        if dbox(p).right > x - STRIP_UM / 2 and dbox(p).left < x + STRIP_UM / 2:
            cut_m1.insert(p)
    cut_m1 &= strip
    cut_tm2 = straps & strip
    labelled = 0
    if a.label_west:
        # The spec names each supply once (its pin at the die edge). Which
        # TopMetal2 straps are which supply follows from the two labels: a
        # supply's straps repeat at the PDN pitch from its label's strap.
        pitch = 75.6
        by_net = {}
        for s_ in texts_on((134, 25)):
            if s_.text.string in ("VDD", "VSS"):
                by_net[s_.text.string] = s_.text.trans.disp.to_dtype(ly.dbu).y
        if set(by_net) != {"VDD", "VSS"}:
            raise SystemExit(f"need a VDD and a VSS label on 134/25 to label the west straps; found {sorted(by_net)}")
        li = ly.find_layer(*LABEL)
        west = set()
        for p_ in tm2.each():
            d_ = dbox(p_)
            if p_.is_box() and abs(d_.height() - STRAP_UM) < TOL_UM and d_.width() > 20.0:
                for net, y0 in by_net.items():
                    if abs(((d_.center().y - y0 + pitch / 2) % pitch) - pitch / 2) < 0.05:
                        west.add((net, round(d_.center().y, 2)))
        for net, y in sorted(west, key=lambda t: t[1]):
            top.shapes(li).insert(kdb.Text(net, kdb.Trans(kdb.Vector(0, 0), int(1.0 / dbu), int(y / dbu))))
            labelled += 1
    replace(M1, m1 - cut_m1)
    replace(TM2, tm2 - cut_tm2)
    report = {
        "control": "cut",
        "top": top_cell_name,
        "die_um": [bb.width(), bb.height()],
        "x_um": round(x, 4),
        "strip_width_um": STRIP_UM,
        "metal1_rails_crossing": rails.count(),
        "topmetal2_straps_crossing": straps.count(),
        "metal1_pieces_removed": cut_m1.count(),
        "metal1_area_um2_removed": round(um2(cut_m1), 4),
        "topmetal2_pieces_removed": cut_tm2.count(),
        "topmetal2_area_um2_removed": round(um2(cut_tm2), 4),
        "west_labels_added": labelled,
    }
else:
    rails = rail_labels()
    tm2, tv2, tm1, tv1 = region(TM2), region(TV2), region(TM1), region(TV1)
    label = kdb.Region()
    for s in texts_on((134, 25)):
        if s.text.string == a.strap_net:
            p = s.text.trans.disp.to_dtype(ly.dbu).to_p()
            label += kdb.Region(kdb.DBox(p.x - TOL_UM, p.y - TOL_UM, p.x + TOL_UM, p.y + TOL_UM).to_itype(dbu))
    if label.is_empty():
        raise SystemExit(f"no {a.strap_net} label on 134/25")
    strap2 = tm2.interacting(label)
    # The labelled horizontal strap identifies the net. Its contacts alone
    # cover only one crossing of each vertical strap.
    straps1 = tm1.interacting(tv2.interacting(strap2))
    xs = sorted({dbox(p).center().x for p in straps1.each()})
    if a.index >= len(xs):
        raise SystemExit(f"{a.strap_net} has {len(xs)} TopMetal1 straps here; index {a.index} is out of range")
    pick = xs[a.index]
    victim = boxes(straps1, lambda d: abs(d.center().x - pick) < TOL_UM)
    cut2, cut1 = tv2.interacting(victim), tv1.interacting(victim)
    replace(TM1, tm1 - victim)
    replace(TV2, tv2 - cut2)
    replace(TV1, tv1 - cut1)
    report = {
        "control": "remove-strap",
        "net": a.strap_net,
        "index": a.index,
        "topmetal1_straps_of_net": len(xs),
        "x_um": pick,
        "topmetal1_area_um2_removed": round(um2(victim), 4),
        "topvia2_cuts_removed": cut2.count(),
        "topvia1_cuts_removed": cut1.count(),
        "metal1_rails_labelled_vdd": rails["VDD"],
        "metal1_rails_labelled_vss": rails["VSS"],
        "metal1_rails_unnamed": rails["unnamed"],
    }

# No write timestamps: the same control of the same stream is the same bytes,
# so the sha256 a record keeps can be checked by writing the copy again.
opts = kdb.SaveLayoutOptions()
opts.gds2_write_timestamps = False
ly.write(a.gds_out, opts)
for k, v in report.items():
    print(f"{k}: {v}")
