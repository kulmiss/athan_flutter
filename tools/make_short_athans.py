#!/usr/bin/env python3
"""Make the "Short · Takbeer" Athans by clipping the full recordings.

Each full Athan in android/app/src/main/res/raw/athan_*.ogg is cut after its
first two takbeers ("Allahu akbar, Allahu akbar"), faded out over 1.0 s, and saved as
athan_short_<name>.ogg. Matching entries ("short": true) are written into
assets/data/athans.json.

How the cut point is found
  The loudness envelope (50 ms frames) splits the recording into sung phrases
  separated by breaths. A very short opening breath (< 5 s) is merged into the
  phrase after it. The clip ends at the end of the 1st phrase (+0.8 s of the
  natural reverb tail). Dead gaps longer than 6 s inside the clip are shortened.

Usage (from the project root; needs Python 3, numpy and ffmpeg on PATH):
  python tools/make_short_athans.py

Listen to the results afterwards: a few reciters phrase differently and may
need a manual cut (edit CUT_OVERRIDES below, value in seconds).
"""
import json
import os
import re
import subprocess

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, "android", "app", "src", "main", "res", "raw")
CATALOG = os.path.join(ROOT, "assets", "data", "athans.json")

# Near-duplicates whose opening takbeer is the same as another recording.
SKIP = {"athan_fajr_doha", "athan_fajr_mishary_alafasy", "athan_doha_asr", "athan_doha_dhuhr", "athan_doha_isha"}
# Recordings with heavy reverb need a tighter loudness threshold.
LOW_THRESHOLD = {"athan_mansoor_al_zahrani", "athan_nasser_al_qatami", "athan_yasser_al_dosari"}
# Manual cut points (seconds) if the automatic one is wrong for a reciter.
CUT_OVERRIDES: dict[str, float] = {}
FADE_S = 1.0


def envelope_db(path: str) -> np.ndarray:
    pcm = subprocess.run(
        ["ffmpeg", "-v", "quiet", "-i", path, "-ac", "1", "-ar", "8000", "-f", "s16le", "-"],
        capture_output=True, check=True,
    ).stdout
    x = np.frombuffer(pcm, np.int16).astype(np.float32) / 32768
    hop = 400  # 50 ms at 8 kHz
    n = len(x) // hop
    rms = np.sqrt((x[: n * hop].reshape(n, hop) ** 2).mean(1) + 1e-12)
    return 20 * np.log10(rms)


def voiced_segments(db: np.ndarray, rel_db: float) -> list[list[float]]:
    on = db > np.percentile(db, 95) - rel_db
    segs, i = [], 0
    while i < len(on):
        if on[i]:
            j = i
            while j < len(on) and on[j]:
                j += 1
            segs.append([i * 0.05, j * 0.05])
            i = j
        else:
            i += 1
    merged: list[list[float]] = []
    for s in segs:
        if merged and s[0] - merged[-1][1] < 0.35:
            merged[-1][1] = s[1]
        else:
            merged.append(s)
    return [s for s in merged if s[1] - s[0] >= 0.6]


def short_name(src_id: str) -> str:
    name = src_id.replace("athan_doha_maghrib", "athan_doha").replace("athan_fajr_", "athan_")
    return name.replace("athan_", "athan_short_", 1)


def main() -> None:
    catalog = [e for e in json.load(open(CATALOG, encoding="utf-8")) if not e.get("short")]
    by_id = {e["file"].rsplit(".", 1)[0]: e for e in catalog}

    for f in sorted(os.listdir(RAW)):
        if not (f.startswith("athan_") and f.endswith(".ogg")) or f.startswith("athan_short_"):
            continue
        src = f[:-4]
        if src in SKIP:
            continue
        segs = voiced_segments(envelope_db(os.path.join(RAW, f)), 9 if src in LOW_THRESHOLD else 18)
        phrases: list[list[float]] = []
        for s in segs:
            if phrases and phrases[-1][1] - phrases[-1][0] < 5:
                phrases[-1][1] = s[1]
            else:
                phrases.append(list(s))
        if not phrases:
            print(f"skip {src}: could not find the takbeer phrase")
            continue
        end = phrases[0][1]
        nxt = phrases[1][0] if len(phrases) > 1 else end + 1
        cut = CUT_OVERRIDES.get(src, round(min(end + 0.8, nxt - 0.05), 2))

        keep = [[0.0, cut]]
        used = [s for s in segs if s[0] < cut]
        for a, b in zip(used, used[1:]):
            if b[0] - a[1] > 6:
                last = keep.pop()
                keep += [[last[0], a[1] + 0.6], [b[0] - 0.6, last[1]]]
        total = sum(b - a for a, b in keep)

        name = short_name(src)
        parts = "".join(f"[0:a]atrim={a}:{b},asetpts=PTS-STARTPTS[p{i}];" for i, (a, b) in enumerate(keep))
        graph = (parts + "".join(f"[p{i}]" for i in range(len(keep)))
                 + f"concat=n={len(keep)}:v=0:a=1,afade=t=out:st={total - FADE_S:.2f}:d={FADE_S}[o]")
        subprocess.run(
            ["ffmpeg", "-v", "error", "-y", "-i", os.path.join(RAW, f), "-filter_complex", graph, "-map", "[o]",
             "-ac", "1", "-ar", "48000", "-c:a", "libopus", "-b:a", "48k", os.path.join(RAW, name + ".ogg")],
            check=True,
        )

        meta = by_id.get(src, {"title": src, "region": "", "file": f})
        title = re.sub(r"\s*[-–]\s*(Fajr|Maghrib|Dhuhr|Asr|Isha)\b", "", meta["title"]).strip()
        if title.startswith("Fajr adhan"):
            title = "Unnamed muezzin"
        catalog.append({
            "file": name + ".ogg",
            "title": title,
            "region": meta.get("region", ""),
            "fajr": False,
            "short": True,
            "duration_s": round(total, 1),
            "source_url": meta.get("source_url", ""),
            "licence": meta.get("licence", ""),
            "credit": f"First two takbeers only, clipped from {f} (first {cut:.1f} s, fade-out). " + meta.get("credit", ""),
        })
        flag = "  <-- short, please listen" if total < 6 else ""
        print(f"{name:<40} {total:5.1f} s{flag}")

    with open(CATALOG, "w", encoding="utf-8") as out:
        out.write(json.dumps(catalog, indent=2, ensure_ascii=False) + "\n")


if __name__ == "__main__":
    main()
