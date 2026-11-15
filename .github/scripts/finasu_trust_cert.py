#!/usr/bin/env python3
"""Point FinaSU's trusted-manager signature (Kbuild) at a given certificate.

Usage: finasu_trust_cert.py <Kbuild> <size_hex> <sha256>

Rewrites every EXPECTED_SIZE / EXPECTED_HASH value in the Kbuild, in both the
`KSU_EXPECTED_SIZE := 0x033b` form and the `-DEXPECTED_SIZE=0x033b` form.
Exit codes: 0 patched, 3 pattern not found (Kbuild untouched), 2 bad usage.
"""
import re
import sys

SIZE_RE = re.compile(r"^(?!\s*#)(?P<line>.*EXPECTED_SIZE\b.*)$")
HASH_RE = re.compile(r"^(?!\s*#)(?P<line>.*EXPECTED_HASH\b.*)$")
HEX_SIZE = re.compile(r"0[xX][0-9a-fA-F]+")
HEX_HASH = re.compile(r"[0-9a-fA-F]{64}")


def main():
    if len(sys.argv) != 4:
        print(__doc__, file=sys.stderr)
        return 2
    path, size, digest = sys.argv[1:]
    if not re.fullmatch(r"0x[0-9a-f]+", size) or not re.fullmatch(r"[0-9a-f]{64}", digest):
        print(f"bad cert values: {size} {digest}", file=sys.stderr)
        return 2
    with open(path, encoding="utf-8") as f:
        lines = f.read().split("\n")
    n_size = n_hash = 0
    for i, ln in enumerate(lines):
        if SIZE_RE.match(ln) and HEX_SIZE.search(ln):
            lines[i] = HEX_SIZE.sub(size, ln, count=1)
            n_size += 1
        elif HASH_RE.match(ln) and HEX_HASH.search(ln):
            lines[i] = HEX_HASH.sub(digest, ln, count=1)
            n_hash += 1
    if not n_size or not n_hash:
        print(f"EXPECTED_SIZE/HASH not found in {path} (size={n_size} hash={n_hash})", file=sys.stderr)
        return 3
    with open(path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))
    print(f"patched {n_size} size + {n_hash} hash line(s) in {path}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
