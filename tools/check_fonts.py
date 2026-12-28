#!/usr/bin/env python3
"""source/*.mc 문자열의 한글 등 비ASCII 글자가 Label, Tiny 글꼴에 모두 있는지 검사한다. 빠지면 종료 코드 2."""
import re, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def main():
    used = set()
    for p in sorted((ROOT / "source").glob("*.mc")):
        for s in re.findall(r'"([^"\n]*)"', p.read_text("utf-8")):
            used |= {c for c in s if ord(c) > 0x7F}
    bad = False
    for name in ("Label", "Tiny"):
        fnt = (ROOT / "resources" / "fonts" / f"{name}.fnt").read_text("utf-8")
        ids = {int(n) for n in re.findall(r"^char id=(\d+)", fnt, re.M)}
        missing = "".join(sorted(c for c in used if ord(c) not in ids))
        if missing:
            bad = True
            print(f"{name}.fnt 에 없는 글자: {missing}")
    if bad:
        print("tools/make_fonts.py 를 실행한 뒤 다시 빌드해 주세요.")
        return 2
    print(f"글꼴 검사 통과: {len(used)}자가 Label, Tiny 에 모두 있습니다.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
