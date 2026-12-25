#!/usr/bin/env bash
set -euo pipefail

OUT_DIR="${1:-build}"
mkdir -p "$OUT_DIR"

if ! command -v iasl >/dev/null 2>&1; then
  echo "error: iasl not found (install acpica-tools)" >&2
  exit 1
fi

iasl -p "$OUT_DIR/SSDT-TOUCH" SSDT-TOUCH.dsl

python3 - "$OUT_DIR/SSDT-TOUCH.aml" << 'PYEOF'
import struct, sys
path = sys.argv[1]
data = open(path, "rb").read()
sig, length, rev, csum = struct.unpack_from("<4sIBB", data, 0)
mod = sum(data) & 0xFF
print(f"{path}: sig={sig!r} len={len(data)} header_len={length} rev={rev} csum=0x{csum:02x} mod256={mod}")
if sig != b"SSDT" or len(data) != length or mod != 0:
    raise SystemExit("FAIL: invalid ACPI table header or checksum")
print("PASS: SSDT header, length, and checksum are valid.")
PYEOF
