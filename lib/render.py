#!/usr/bin/env python3
"""Render ${VAR} placeholders in manifest templates (envsubst fallback)."""

from __future__ import annotations

import os
import re
import sys
from pathlib import Path


def render_text(content: str, env: dict[str, str]) -> str:
    def replace(match: re.Match[str]) -> str:
        key = match.group(1)
        if key not in env:
            raise KeyError(f"Unset template variable: {key}")
        return env[key]

    return re.sub(r"\$\{([A-Za-z_][A-Za-z0-9_]*)\}", replace, content)


def main() -> int:
    if len(sys.argv) != 3:
        print("Usage: render.py <template> <output>", file=sys.stderr)
        return 1

    src, dst = Path(sys.argv[1]), Path(sys.argv[2])
    content = src.read_text(encoding="utf-8")
    rendered = render_text(content, {k: v for k, v in os.environ.items()})
    dst.parent.mkdir(parents=True, exist_ok=True)
    dst.write_text(rendered, encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
