"""Counts metadata.md's texts against App Store Connect's limits."""

import re
import sys
from pathlib import Path

LIMITS = {"Subtitle": 30, "Promotional text": 170, "Keywords": 100, "Description": 4000}

text = Path(__file__).with_name("metadata.md").read_text()
ok = True
for section in re.split(r"\n## ", text)[1:]:
    language = section.splitlines()[0]
    for field, limit in LIMITS.items():
        match = re.search(rf"\*\*{field}\*\* \(\d+\)\n(.*?)(?=\n\*\*|\n---|\Z)", section, re.S)
        if not match:
            continue
        value = match.group(1).strip()
        mark = "ok" if len(value) <= limit else "TOO LONG"
        ok &= len(value) <= limit
        print(f"{language:14} {field:17} {len(value):5}/{limit}  {mark}")
sys.exit(0 if ok else 1)
