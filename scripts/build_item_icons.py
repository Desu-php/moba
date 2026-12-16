"""Compatibility entry point for the vector atlas builder."""
from pathlib import Path
from subprocess import run


if __name__ == "__main__":
    run(["node", "scripts/build_item_icons.cjs"], cwd=Path(__file__).resolve().parents[1], check=True)
