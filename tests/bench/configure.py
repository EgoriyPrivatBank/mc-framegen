#!/usr/bin/env python3
"""Set shader + SuperResolution options for a benchmark case (line based, keeps comments)."""
import argparse, re, sys
from pathlib import Path

ap = argparse.ArgumentParser()
ap.add_argument("--sr", required=True, help="path to super_resolution/config.toml")
ap.add_argument("--iris", required=True, help="path to iris.properties")
ap.add_argument("--shader", required=True, choices=["bsl", "sundial", "complementary", "none"])
ap.add_argument("--presentation", required=True, choices=["OPENGL", "VULKAN"])
ap.add_argument("--fg", required=True, choices=["OFF", "X2"])
ap.add_argument("--low-latency", required=True, choices=["none", "superresolution:nv_reflex"])
ap.add_argument("--reflex", required=True, choices=["OFF", "ON", "BOOST"])
ap.add_argument("--upscale", default="true", choices=["true", "false"])
ap.add_argument("--stabilize", default="true", choices=["true", "false"])
ap.add_argument("--log-frame-rate", default="true", choices=["true", "false"])
ap.add_argument("--present-indicator", default="false", choices=["true", "false"])
args = ap.parse_args()

SHADERS = {
    "bsl": "BSL_v10.1.10.zip",
    "sundial": "Sundial_Lite_v1.3.0.zip",
    "complementary": "ComplementaryUnbound_r5.10.1.zip",
}

def set_toml(path: Path, updates: dict, section_updates: dict):
    lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
    section = ""
    out = []
    seen = set()
    for line in lines:
        m = re.match(r"^\s*\[([^\]]+)\]\s*$", line)
        if m:
            section = m.group(1).strip()
            out.append(line)
            continue
        m = re.match(r"^(\s*)([A-Za-z0-9_]+)(\s*)=(.*)$", line)
        if m:
            key = m.group(2)
            indent, eq, _ = m.group(1), m.group(3), m.group(4)
            val = None
            if section == "" and key in updates:
                val = updates[key]
            elif section in section_updates and key in section_updates[section]:
                val = section_updates[section][key]
            if val is not None:
                out.append(f"{indent}{key}{eq}= {val}")
                seen.add((section, key))
                continue
        out.append(line)
    path.write_text("\n".join(out) + "\n", encoding="utf-8")

def set_props(path: Path, updates: dict):
    lines = path.read_text(encoding="utf-8", errors="replace").splitlines() if path.is_file() else []
    seen = set()
    out = []
    for line in lines:
        m = re.match(r"^([A-Za-z0-9_]+)=(.*)$", line)
        if m and m.group(1) in updates:
            out.append(f"{m.group(1)}={updates[m.group(1)]}")
            seen.add(m.group(1))
        else:
            out.append(line)
    for k, v in updates.items():
        if k not in seen:
            out.append(f"{k}={v}")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("\n".join(out) + "\n", encoding="utf-8")

fg = args.fg
sr = Path(args.sr)
set_toml(sr,
    {
        "enable_upscale": args.upscale,
        "upscale_ratio": "1.7",
        "upscale_algo": '"fsr1"',
    },
    {
        "presentation": {"backend": f'"{args.presentation}"'},
        "debug": {
            "skip_init_vulkan": "true" if args.presentation == "OPENGL" else "false",
            "log_frame_rate": args.log_frame_rate,
            "enable_present_indicator": args.present_indicator,
        },
        "frame_generation": {
            "mode": f'"{fg}"',
            "stabilize_frame_rate": args.stabilize,
            "provider": '"superresolution:dlss_fg"' if fg == "X2" else '"superresolution:off"',
            "backend": '"wisteria:ngx"' if fg == "X2" else '"superresolution:auto"',
        },
        "low_latency": {"mode": f'"{args.low_latency}"'},
        "low_latency.nv_reflex": {"mode": f'"{args.reflex}"'},
    })

shader = SHADERS.get(args.shader)
set_props(Path(args.iris), {
    "enableShaders": "false" if shader is None else "true",
    **({"shaderPack": shader} if shader else {}),
})
print(f"configured: shader={args.shader} presentation={args.presentation} fg={fg} "
      f"low_latency={args.low_latency} reflex={args.reflex} upscale={args.upscale}")
