#!/usr/bin/env python3
"""Export a disposable Web benchmark without changing the game's startup scene."""

import argparse
from pathlib import Path
import shutil

from benchmark import GODOT, ROOT, run_checked, staged_project


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--ref", help="Build a committed Git revision with the current benchmark harness")
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    with staged_project(args.ref) as project:
        run_checked([GODOT, "--headless", "--path", str(project),
                     "--export-release", "Web", str(output / "index.html")])
    shutil.copy2(ROOT / "tests" / "benchmark_rendering.html", output / "benchmark.html")
    print(f"Benchmark ready: {output / 'benchmark.html'}")


if __name__ == "__main__":
    main()
