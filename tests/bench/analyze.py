#!/usr/bin/env python3
"""Summarise a benchmark case directory (SR frame-rate lines, GPU samples)."""
import json, re, statistics, sys
from datetime import datetime
from pathlib import Path

def med(xs):
    return statistics.median(xs) if xs else None

def parse_sr(rate_line):
    d = {}
    m = re.match(r"([0-9.]+) fps", rate_line); d["fps"] = float(m.group(1)) if m else None
    m = re.search(r"shown ([0-9.]+) fps \(([0-9.]+) generated\)", rate_line)
    if m: d["shown_fps"] = float(m.group(1)); d["generated_fps"] = float(m.group(2))
    m = re.search(r"frame ([0-9.]+) ms avg, ([0-9.]+) max", rate_line)
    if m: d["frame_avg_ms"] = float(m.group(1)); d["frame_max_ms"] = float(m.group(2))
    m = re.search(r"present real ([0-9.]+)(?: gen ([0-9.]+) max ([0-9.]+)| max ([0-9.]+))? ms", rate_line)
    if m:
        d["present_real_ms"] = float(m.group(1))
        if m.group(2):
            d["present_gen_avg_ms"] = float(m.group(2))
            d["present_gen_max_ms"] = float(m.group(3))
    m = re.search(r"latency ([0-9.]+) ms", rate_line)
    if m: d["latency_ms"] = float(m.group(1))
    m = re.search(r"frame generation ([0-9.]+) ms", rate_line)
    if m: d["gpu_per_frame_ms"] = float(m.group(1))
    m = re.search(r"low-latency sleep ([0-9.]+) ms", rate_line)
    if m: d["ll_sleep_ms"] = float(m.group(1))
    m = re.search(r"\| world ([0-9]+) s", rate_line)
    if m: d["world_s"] = int(m.group(1))
    return d

def analyse(case: Path):
    meta = json.loads((case / "meta.json").read_text())
    log = case / "latest.log"
    lines = log.read_text(errors="replace").splitlines() if log.is_file() else []
    t0 = float(meta["sample_start"]) if meta.get("sample_start") else None
    t1 = float(meta["sample_end"]) if meta.get("sample_end") else None
    start_s = datetime.fromtimestamp(t0).strftime("%H:%M:%S") if t0 else None
    end_s = datetime.fromtimestamp(t1).strftime("%H:%M:%S") if t1 else None
    setup = None
    samples = []
    shader_lines = []
    for ln in lines:
        if "Using shaderpack:" in ln or "Loaded shaderpack" in ln:
            shader_lines.append(ln.strip())
        m = re.match(r"^\[(\d\d:\d\d:\d\d)\].*\[SR frame rate\] (.*)$", ln)
        if not m: continue
        ts, body = m.groups()
        if body.startswith("setup:"):
            setup = body
            continue
        if "| world " not in body: continue
        if start_s and end_s:
            if not (start_s <= ts <= end_s): continue
        samples.append(parse_sr(body))
    def col(k):
        return [s[k] for s in samples if s.get(k) is not None]
    out = {
        "label": meta.get("label"),
        "status": meta.get("status"),
        "launch": meta.get("launch"), "shader": meta.get("shader"),
        "presentation": meta.get("presentation"), "fg": meta.get("fg"),
        "low_latency": meta.get("low_latency"), "reflex": meta.get("reflex"),
        "upscale": meta.get("upscale"),
        "screen": meta.get("screen") or (meta.get("shader")),
        "window_hms": [start_s, end_s],
        "n_samples": len(samples),
        "world_range": [min(col("world_s")) if samples else None, max(col("world_s")) if samples else None],
        "base_fps_median": med(col("fps")),
        "output_fps_median": med(col("shown_fps")) or med(col("fps")),
        "generated_fps_median": med(col("generated_fps")),
        "frame_avg_ms_median": med(col("frame_avg_ms")),
        "frame_max_ms_median": med(col("frame_max_ms")),
        "present_real_ms_median": med(col("present_real_ms")),
        "present_gen_ms_median": med(col("present_gen_avg_ms")),
        "ll_sleep_ms_median": med(col("ll_sleep_ms")),
        "latency_ms_median": med(col("latency_ms")),
        "gpu_per_frame_ms_median": med(col("gpu_per_frame_ms")),
        "setup": setup,
        "shader_lines": shader_lines[:3],
    }
    # GPU util + VRAM from sampler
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
                raw = p[1]
                if "," in raw:
                    a, b = raw.split(",", 1); utils.append(float(a)); mems.append(float(b))
                else:
                    v = p[2] if len(p) > 2 else raw; utils.append(float(raw)); mems.append(float(v))
            except ValueError:
                continue
    out["gpu_util_median_pct"] = med(utils)
    out["gpu_vram_median_mib"] = med(mems)
    out["gpu_samples"] = len(utils)
    return out

if __name__ == "__main__":
    for d in sys.argv[1:]:
        print(json.dumps(analyse(Path(d)), ensure_ascii=False))
