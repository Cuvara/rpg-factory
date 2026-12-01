#!/usr/bin/env python3
"""Fake texgen for the rebuild tests, standard library only: 'build <texspec> --out <out>'.

The texspec is JSON: {"copy": "<png next to the texspec>"} writes that file to <out>; "append_hex" appends those
bytes (a drifted rebuild); "fail" makes the run exit 1 with that message on stderr. No UnityVFX needed."""
import json
import shutil
import sys
from pathlib import Path


def main(argv):
    if len(argv) != 5 or argv[1] != "build" or argv[3] != "--out":
        print("usage: fake-texgen.py build <texspec> --out <out>", file=sys.stderr)
        return 2
    texspec = Path(argv[2])
    spec = json.loads(texspec.read_text(encoding="utf-8"))
    if "fail" in spec:
        print(spec["fail"], file=sys.stderr)
        return 1
    shutil.copyfile(texspec.parent / spec["copy"], argv[4])
    if spec.get("append_hex"):
        with open(argv[4], "ab") as f:
            f.write(bytes.fromhex(spec["append_hex"]))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
