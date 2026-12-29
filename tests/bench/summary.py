#!/usr/bin/env python3
"""Print a comparison table for benchmark case directories."""
import argparse, json, re, statistics, sys
from datetime import datetime
from pathlib import Path

def med(xs):
    return statistics.median(xs) if xs else None

def hms_to_epoch(ref_epoch, ts):
    d = datetime.fromtimestamp(ref_epoch)
    h, m, s = (int(x) for x in ts.split(":"))
    e = d.replace(hour=h, minute=m, second=s, microsecond=0).timestamp()
    if e < ref_epoch - 43200:
        e += 86400
    elif e > ref_epoch + 43200:
        e -= 86400
    return e
def mean(xs):
    return statistics.mean(xs) if xs else None
def mx(xs):
    return max(xs) if xs else None

def parse(rate):
    d = {}
    m = re.match(r"([0-9.]+) fps", rate); d["fps"] = float(m.group(1)) if m else None
    m = re.search(r"shown ([0-9.]+) fps \(([0-9.]+) generated\)", rate)
    if m: d["shown"] = float(m.group(1)); d["gen"] = float(m.group(2))
    m = re.search(r"frame ([0-9.]+) ms avg, ([0-9.]+) max", rate)
    if m: d["frame"] = float(m.group(1)); d["frame_max"] = float(m.group(2))
    m = re.search(r"present real ([0-9.]+)(?: gen ([0-9.]+) max ([0-9.]+)| max ([0-9.]+))? ms", rate)
    if m:
        d["preal"] = float(m.group(1))
        if m.group(2):
            d["pgen"] = float(m.group(2)); d["pgen_max"] = float(m.group(3))
    m = re.search(r"low-latency sleep ([0-9.]+) ms", rate)
    if m: d["llsleep"] = float(m.group(1))
    m = re.search(r"latency ([0-9.]+) ms", rate)
    if m: d["latency"] = float(m.group(1))
    m = re.search(r"SR GPU per frame: (?:frame generation )?([0-9.]+) ms", rate)
    if m: d["fg_gpu"] = float(m.group(1))
    m = re.search(r"\| world ([0-9]+) s", rate)
    if m: d["world"] = int(m.group(1))
    return d

def analyse(case, age_from=None, age_to=None):
    meta = json.loads((case / "meta.json").read_text())
    log = case / "latest.log"
    lines = log.read_text(errors="replace").splitlines() if log.is_file() else []
    if age_from is not None:
        t0 = t1 = None
    else:
        t0 = float(meta["sample_start"]) if meta.get("sample_start") else None
        t1 = float(meta["sample_end"]) if meta.get("sample_end") else None
    s0 = datetime.fromtimestamp(t0).strftime("%H:%M:%S") if t0 else None
    s1 = datetime.fromtimestamp(t1).strftime("%H:%M:%S") if t1 else None
    samples, setup, sample_ts = [], None, []
    for ln in lines:
        m = re.match(r"^\[(\d\d:\d\d:\d\d)\].*\[SR frame rate\] (.*)$", ln)
        if not m: continue
        ts, body = m.groups()
        if body.startswith("setup:"):
            setup = body; continue
        if "| world " not in body: continue
        d = parse(body)
        if age_from is not None and not (age_from <= d.get("world", -1) <= age_to):
            continue
        if s0 and s1 and not (s0 <= ts <= s1):
            continue
        samples.append(d)
        sample_ts.append(ts)
    if age_from is not None and sample_ts and meta.get("sample_start"):
        ref = float(meta["sample_start"])
        t0 = hms_to_epoch(ref, sample_ts[0])
        t1 = hms_to_epoch(ref, sample_ts[-1]) + 1
    def col(k): return [x[k] for x in samples if x.get(k) is not None]
    o = {
        "label": meta.get("label"), "status": meta.get("status"),
        "shader": meta.get("shader"), "launch": meta.get("launch"),
        "pres": meta.get("presentation"), "fg": meta.get("fg"),
        "lowlat": meta.get("low_latency"), "reflex": meta.get("reflex"),
        "n": len(samples),
        "base": med(col("fps")), "out": med(col("shown")) if col("shown") else med(col("fps")),
        "gen": med(col("gen")), "frame": med(col("frame")),
        "frame_max_p50": med(col("frame_max")), "frame_max_p95": (sorted(col("frame_max"))[int(0.95*(len(col("frame_max"))-1))] if col("frame_max") else None),
        "preal": med(col("preal")), "pgen": med(col("pgen")),
        "llsleep": med(col("llsleep")), "latency": med(col("latency")),
        "fg_gpu": med(col("fg_gpu")),
        "setup": setup,
    }
    utils, mems = [], []
    gpu = case / "gpu.log"
    if gpu.is_file():
        for ln in gpu.read_text(errors="replace").splitlines():
            p = ln.split()
            if len(p) < 2: continue
            try: ts = float(p[0])
            except ValueError: continue
            if t0 and t1 and not (t0 <= ts <= t1): continue
            try:
                a = p[1].replace(",", " ").split()
                if len(a) >= 2: utils.append(float(a[0])); mems.append(float(a[1]))
            except ValueError: pass
    o["gpu_util_med"] = med(utils); o["gpu_util_max"] = mx(utils)
    o["vram_med"] = med(mems); o["vram_max"] = mx(mems)
    return o

if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("dirs", nargs="+")
    ap.add_argument("--age-from", type=int); ap.add_argument("--age-to", type=int)
    ap.add_argument("--json-out")
    a = ap.parse_args()
    rows = []
    for d in a.dirs:
        try:
            rows.append(analyse(Path(d), a.age_from, a.age_to))
        except Exception as e:
            rows.append({"label": d, "error": str(e)})
    def f(v, n=2): return "" if v is None else (f"{v:.{n}f}")
    print(f"{'case':32} {'base':>6} {'out':>6} {'gen':>6} {'frame':>6} {'fmax':>6} {'preal':>6} {'pgen':>6} {'llslp':>6} {'lat':>6} {'fggpu':>6} {'gpu%':>6} {'vram':>7}")
    for r in rows:
        if "error" in r: print(r["label"], "ERROR", r["error"]); continue
        print(f"{r['label']:32} {f(r['base']):>6} {f(r['out']):>6} {f(r['gen']):>6} {f(r['frame']):>6} {f(r['frame_max_p50']):>6} {f(r['preal']):>6} {f(r['pgen']):>6} {f(r['llsleep']):>6} {f(r['latency']):>6} {f(r['fg_gpu']):>6} {f(r['gpu_util_med'],0):>6} {f(r['vram_med'],0):>7}")
    if a.json_out:
        Path(a.json_out).write_text(json.dumps(rows, ensure_ascii=False, indent=2))
