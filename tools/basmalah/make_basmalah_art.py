#!/usr/bin/env python3
"""Turns the public-domain Basmalah calligraphy (SVG) into the app's vector asset.

    python3 tools/basmalah/make_basmalah_art.py            # write assets/data/basmalah_art.json
    python3 tools/basmalah/make_basmalah_art.py --check    # also write a normalised SVG to compare

Source (kept next to this script, unchanged): Basmalah-1wm.svg
  https://commons.wikimedia.org/wiki/File:Basmalah-1wm.svg
  Author: Abdelghani AZZI. Licence: public domain (Wikimedia Commons).

Nothing in the calligraphy is changed: every path is copied, only rewritten
from SVG's many path commands into five simple absolute ones the app draws
(M, L, C, Q, A, Z), with coordinates rounded to 0.01 of a unit (the drawing
is 1064 x 1397 units). The circles (the small dots) are kept as circles.
"""
import json
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
SRC = HERE / 'Basmalah-1wm.svg'
OUT = ROOT / 'assets' / 'data' / 'basmalah_art.json'

SOURCE = {
    'title': 'Basmalah Arabic calligraphy (Thuluth)',
    'file': 'https://commons.wikimedia.org/wiki/File:Basmalah-1wm.svg',
    'author': 'Abdelghani AZZI',
    'licence': 'Public domain',
}

NUM = re.compile(r'[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?')


def tokens(d):
    """Command letters and numbers. Arc flags may be written without spaces
    ("a5 5 0 011 1"), so the parser below reads them one character at a time."""
    i = 0
    while i < len(d):
        ch = d[i]
        if ch.isalpha():
            yield ch
            i += 1
        elif ch in ' ,\t\n\r':
            i += 1
        else:
            m = NUM.match(d, i)
            if not m:
                raise ValueError(f'Bad path data near: {d[i:i + 20]!r}')
            yield m.group(0)
            i = m.end()


def flag(stream):
    """Read one arc flag (0 or 1), even when glued to the next number."""
    t = next(stream)
    if t[0] in '01' and len(t) > 1:
        return int(t[0]), t[1:]
    return int(float(t)), None


def normalise(d):
    """SVG path data -> list of absolute commands [(cmd, [numbers])]."""
    out = []
    toks = list(tokens(d))
    pos = 0

    def peek():
        return toks[pos] if pos < len(toks) else None

    def num():
        nonlocal pos
        v = float(toks[pos])
        pos += 1
        return v

    x = y = sx = sy = 0.0
    last_c2 = None  # last cubic control point (for S)
    last_q = None   # last quadratic control point (for T)
    cmd = None
    while pos < len(toks):
        t = peek()
        if t.isalpha():
            cmd = t
            pos += 1
            if cmd in 'Zz':
                out.append(('Z', []))
                x, y = sx, sy
                last_c2 = last_q = None
                continue
        elif cmd is None:
            raise ValueError('Path data must start with a command')
        rel = cmd.islower()
        c = cmd.upper()
        ox, oy = (x, y) if rel else (0.0, 0.0)
        if c == 'M':
            x, y = num() + ox, num() + oy
            sx, sy = x, y
            out.append(('M', [x, y]))
            cmd = 'l' if rel else 'L'  # following pairs are line-tos
            last_c2 = last_q = None
        elif c == 'L':
            x, y = num() + ox, num() + oy
            out.append(('L', [x, y]))
            last_c2 = last_q = None
        elif c == 'H':
            x = num() + (x if rel else 0.0)
            out.append(('L', [x, y]))
            last_c2 = last_q = None
        elif c == 'V':
            y = num() + (y if rel else 0.0)
            out.append(('L', [x, y]))
            last_c2 = last_q = None
        elif c == 'C':
            x1, y1, x2, y2 = num() + ox, num() + oy, num() + ox, num() + oy
            x, y = num() + ox, num() + oy
            out.append(('C', [x1, y1, x2, y2, x, y]))
            last_c2, last_q = (x2, y2), None
        elif c == 'S':
            x1, y1 = (2 * x - last_c2[0], 2 * y - last_c2[1]) if last_c2 else (x, y)
            x2, y2 = num() + ox, num() + oy
            x, y = num() + ox, num() + oy
            out.append(('C', [x1, y1, x2, y2, x, y]))
            last_c2, last_q = (x2, y2), None
        elif c == 'Q':
            x1, y1 = num() + ox, num() + oy
            x, y = num() + ox, num() + oy
            out.append(('Q', [x1, y1, x, y]))
            last_q, last_c2 = (x1, y1), None
        elif c == 'T':
            x1, y1 = (2 * x - last_q[0], 2 * y - last_q[1]) if last_q else (x, y)
            x, y = num() + ox, num() + oy
            out.append(('Q', [x1, y1, x, y]))
            last_q, last_c2 = (x1, y1), None
        elif c == 'A':
            rx, ry, rot = abs(num()), abs(num()), num()
            # flags: may be glued ("011")
            large, rest = flag_from(toks, pos)
            pos = rest
            sweep, rest = flag_from(toks, pos)
            pos = rest
            x, y = num() + ox, num() + oy
            out.append(('A', [rx, ry, rot, float(large), float(sweep), x, y]))
            last_c2 = last_q = None
        else:
            raise ValueError(f'Unsupported command {cmd}')
    return out


def flag_from(toks, pos):
    """Arc flag at toks[pos]; splits a glued token like '011.5' in place."""
    t = toks[pos]
    if len(t) > 1 and t[0] in '01' and not t.startswith(('0.', '1.')):
        toks[pos] = t[1:]
        return int(t[0]), pos
    if len(t) > 1 and t[0] in '01' and t[1] == '.':
        # "0.5" is a number, never a flag; flags are only 0 or 1
        raise ValueError(f'Unexpected arc flag {t!r}')
    return int(float(t)), pos + 1


def fmt(v):
    s = f'{v:.2f}'.rstrip('0').rstrip('.')
    return '0' if s in ('-0', '') else s


def to_d(cmds):
    return ''.join(c + ' '.join(fmt(v) for v in vals) for c, vals in cmds)


def main():
    svg = SRC.read_text(encoding='utf-8')
    vb = [float(v) for v in re.search(r'viewBox="([^"]+)"', svg).group(1).split()]
    paths = [to_d(normalise(d)) for d in re.findall(r'<path[^>]*\sd="([^"]+)"', svg)]
    circles = [[float(a), float(b), float(c)] for a, b, c in
               re.findall(r'<circle cx="([^"]+)" cy="([^"]+)" r="([^"]+)"', svg)]
    if len(paths) != 5 or len(circles) != 9:
        raise SystemExit(f'Unexpected source: {len(paths)} paths, {len(circles)} circles')
    data = {
        'about': 'Generated by tools/basmalah/make_basmalah_art.py from the public-domain SVG. Do not edit by hand.',
        'source': SOURCE,
        'viewBox': vb,
        'paths': paths,
        'circles': circles,
    }
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(data, separators=(',', ':')), encoding='utf-8')
    print(f'Wrote {OUT} ({OUT.stat().st_size} bytes)')
    if '--check' in sys.argv:
        check = HERE / 'normalised_check.svg'
        body = ''.join(f'<path d="{p}"/>' for p in paths)
        body += ''.join(f'<circle cx="{a}" cy="{b}" r="{c}"/>' for a, b, c in circles)
        check.write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{" ".join(fmt(v) for v in vb)}">{body}</svg>',
                         encoding='utf-8')
        print(f'Wrote {check} (compare it with the source)')


if __name__ == '__main__':
    main()
