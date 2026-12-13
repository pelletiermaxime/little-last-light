#!/usr/bin/env python3
"""Run the Living Light workloads on a disposable copy or compare two reports."""

import argparse
from contextlib import contextmanager
from datetime import datetime, timezone
import hashlib
import io
import json
import os
from pathlib import Path
import re
import shutil
from statistics import median
import subprocess
import sys
import tarfile
import tempfile


GODOT = os.environ.get("GODOT_BIN", "godot")
ROOT = Path(__file__).resolve().parents[1]


def run_checked(command):
    process = subprocess.run(command, capture_output=True, text=True, timeout=300)
    if process.returncode or "ERROR:" in process.stderr or "ERROR:" in process.stdout:
        raise RuntimeError(process.stdout[-500:] + process.stderr[-2300:])
    return process.stdout


@contextmanager
def staged_project(ref):
    """Use exactly the same instrumentation on old tags and the current checkout."""
    source = ROOT
    with tempfile.TemporaryDirectory(prefix="lll-render-benchmark-") as temporary:
        project = Path(temporary) / "project"
        project.mkdir()
        revision = subprocess.check_output(
            ["git", "rev-parse", "--verify", "--end-of-options", (ref or "HEAD") + "^{commit}"],
            cwd=source, text=True,
        ).strip()
        if ref:
            archive = subprocess.check_output(["git", "archive", "--format=tar", revision], cwd=source)
            with tarfile.open(fileobj=io.BytesIO(archive)) as files:
                files.extractall(project, filter="data")
        else:
            revision += "+working-tree"
            shutil.copytree(
                source, project, dirs_exist_ok=True,
                ignore=shutil.ignore_patterns(
                    ".git", ".godot", "export", "node_modules", ".nuxt", ".output",
                    "dist", "test-results", "playwright-report", ".wrangler", ".env*",
                ),
            )
        harness = hashlib.sha256()
        for name in ["benchmark_rendering.gd", "benchmark_rendering.tscn"]:
            shutil.copy2(source / "tests" / name, project / "tests" / name)
            harness.update((project / "tests" / name).read_bytes())
        settings = project / "project.godot"
        text = re.sub(
            r'^run/main_scene=.*$', 'run/main_scene="res://tests/benchmark_rendering.tscn"',
            settings.read_text(), flags=re.MULTILINE,
        )
        # Autoloads read their preferences before the benchmark scene starts.
        text = text.replace('config/name="Little Last Light"', 'config/name="Little Last Light Benchmark"')
        settings.write_text(text + f'\n[benchmark]\nrevision="{revision}"\nharness="{harness.hexdigest()}"\n')
        # Only this disposable export boots a scene under tests/.
        presets = project / "export_presets.cfg"
        presets.write_text(presets.read_text().replace('exclude_filter="tests/*"', 'exclude_filter=""'))
        run_checked([GODOT, "--headless", "--path", str(project), "--editor", "--import"])
        yield project


def parse_run(log):
    lines = log.splitlines()
    metadata = [json.loads(s.removeprefix("RENDER_ENVIRONMENT ")) for s in lines
                if s.startswith("RENDER_ENVIRONMENT ")]
    if len(metadata) != 1 or "RENDER_BENCHMARK_COMPLETE" not in lines:
        raise ValueError("Incomplete benchmark.\n" + log[-1000:])
    rows = [json.loads(s.removeprefix("RENDER_BENCHMARK ")) for s in lines
            if s.startswith("RENDER_BENCHMARK ")]
    return metadata[0], rows


def summarize(report):
    env = report["environment"]
    if env.get("interrupted") or env["step_hz"] != 60:
        raise ValueError("Run interrupted or missing the 60 Hz simulation step")
    keys = [(q, s) for q in env["qualities"] for s in env["scenarios"]]
    buckets = {key: [] for key in keys}
    if len(buckets) != len(keys):
        raise ValueError("Duplicate workloads in report")
    for run in report["runs"]:
        if [(r["quality"], r["scenario"]) for r in run] != keys:
            raise ValueError("Missing, duplicated or out-of-order workloads")
        for key, row in zip(keys, run):
            if row["frames"] != env["frames"] or row["viewport"] != env["viewport"]:
                raise ValueError("Frame count or viewport changed")
            # Summarize each pass first so a run with more activations
            # doesn't count more heavily. Older reports omit these fields.
            activations = row.get("activation_ms")
            buckets[key].append(dict(row, activation_ms=median(activations) if activations else None,
                                     max_ms=row.get("max_ms")))
    if not keys or not report["runs"]:
        raise ValueError("Empty report")
    fields = ["median_ms", "p95_ms", "p99_ms", "frames_over_18ms",
              "median_draw_calls", "static_mib", "video_mib", "activation_ms", "max_ms"]
    return {key: {f: median(r[f] for r in rows) if all(r[f] is not None for r in rows) else None
                  for f in fields} for key, rows in buckets.items()}


def number(value, digits):
    return "-" if value is None else f"{value:.{digits}f}"


def show(report, baseline=None, html=None, labels=("Before", "After"), *, compare_engines=False):
    env = report["environment"]
    current = summarize(report)
    if baseline:
        before = summarize(baseline)
        other = baseline["environment"]
        ignored = {"revision", "qualities"}
        if compare_engines:
            if not other.get("godot") or not env.get("godot"):
                raise ValueError("Engine comparison requires both Godot versions")
            ignored.add("godot")
            labels = (f'{labels[0]} (Godot {other["godot"]})', f'{labels[1]} (Godot {env["godot"]})')
        differences = sorted(k for k in env.keys() | other.keys() if k not in ignored
                             and env.get(k) != other.get(k))
        if differences:
            raise ValueError("Incompatible runs. Different " + ", ".join(differences))
        if other["qualities"] != ["legacy"] and not set(env["qualities"]) <= set(other["qualities"]):
            raise ValueError("Choose matching quality levels")
        if compare_engines:
            print(f'Godot {other["godot"]} → {env["godot"]}')
        print(f'Baseline {other["revision"]} ({len(baseline["runs"])} runs)')
    print(f'{env["mode"]}  {env["revision"]}  {env["window"]}  {env["gpu"] or env["cpu"]}')
    if env["frames"] < 360:
        print("Quick check only. Use full runs for timing comparisons.")
    passes = len(report["runs"])
    print(f'Medians across {passes} {"passes" if passes > 1 else "pass"}, {env["frames"]} frames per workload')
    print("quality  workload              med ms   p95 ms   p99 ms    >18   draws  static MiB  GPU MiB"
          + ("    Δ med    Δ p95   Δ draws" if baseline else ""))
    pairs = []
    for (quality, scenario), row in current.items():
        line = (f'{quality:8} {scenario:20} {row["median_ms"]:8.3f} {row["p95_ms"]:8.3f}'
                f' {row["p99_ms"]:8.3f} {row["frames_over_18ms"]:6g}'
                f' {number(row["median_draw_calls"], 0):>7} {number(row["static_mib"], 1):>11}'
                f' {number(row["video_mib"], 1):>8}')
        if baseline:
            base = before["legacy" if other["qualities"] == ["legacy"] else quality, scenario]
            pairs.append(dict(quality=quality, scenario=scenario, before=base, after=row))
            for metric, digits in [("median_ms", 3), ("p95_ms", 3), ("median_draw_calls", 0)]:
                delta = "-"
                if row[metric] is not None and base[metric] is not None:
                    delta = f'{row[metric] - base[metric]:+.{digits}f}'
                line += f" {delta:>8}"
        print(line)
    if html:
        if html.suffix != ".html":
            raise ValueError("Choose a .html comparison file")
        data = dict(before=other["revision"], environment=env, pairs=pairs, labels=labels,
                    passes=[len(baseline["runs"]), passes])
        template = (ROOT / "scripts" / "benchmark-report.html").read_text(encoding="utf-8")
        html.parent.mkdir(parents=True, exist_ok=True)
        html.write_text(template.replace("/*DATA*/", json.dumps(data).replace("<", r"\u003c")),
                        encoding="utf-8")
        print(f"Saved {html}")


def collect(args):
    report = {"created": datetime.now(timezone.utc).isoformat(), "runs": []}
    with staged_project(args.ref) as project:
        if args.cpu:
            command = [GODOT, "--headless", "--path", str(project)]
        else:
            windows = sys.platform == "win32"
            binary = project.parent / ("bench.exe" if windows else "bench.x86_64")
            run_checked([GODOT, "--headless", "--path", str(project),
                         "--export-release", "Windows" if windows else "Linux", str(binary)])
            command = [str(binary), "--windowed", "--disable-vsync"]
        command += ["--resolution", "1280x720", "--fixed-fps", "60", "--",
                    "--living-light", "--quality=" + args.quality]
        if args.quick:
            command.append("--quick")
        if args.combat:
            command.append("--combat")
        if args.muted:
            command.append("--muted")
        for i in range(args.repeat):
            print(f"Pass {i + 1}/{args.repeat}", flush=True)
            env, rows = parse_run(run_checked(command))
            if env != report.setdefault("environment", env):
                raise ValueError("Environment changed between passes")
            if env["mode"] != ("cpu" if args.cpu else "native"):
                raise ValueError("Unexpected renderer")
            report["runs"].append(rows)
            summarize(report)
    show(report)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2) + "\n")
    print(f"Saved {args.output}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    actions = parser.add_subparsers(dest="action", required=True)
    run = actions.add_parser("run", help="Run a native release build, or an isolated CPU check")
    run.add_argument("output", type=Path, help="JSON report path")
    run.add_argument("--ref", help="Git revision instead of the working tree")
    run.add_argument("--quality", choices=["all", "low", "medium", "high", "reduced"], default="all")
    run.add_argument("--repeat", type=int, default=1)
    run.add_argument("--cpu", action="store_true", help="Headless editor, excludes graphics and audio")
    run.add_argument("--muted", action="store_true")
    run.add_argument("--combat", action="store_true", help="Include Stillness and mass Flare workloads")
    run.add_argument("--quick", action="store_true", help="Smoke test only (12 warmup + 30 samples)")
    compare = actions.add_parser("compare", help="Compare saved native, CPU or Web reports")
    compare.add_argument("before", type=Path)
    compare.add_argument("after", type=Path)
    compare.add_argument("--html", type=Path, help="Write a standalone interactive comparison")
    compare.add_argument("--compare-engines", action="store_true",
                         help="Allow different Godot versions while checking all other conditions")
    args = parser.parse_args()
    try:
        if args.action == "run":
            if args.repeat < 1:
                parser.error("--repeat must be positive")
            if args.output.suffix != ".json":
                parser.error("Choose a .json output file")
            collect(args)
        else:
            show(json.loads(args.after.read_text()), json.loads(args.before.read_text()), args.html,
                 (args.before.stem, args.after.stem), compare_engines=args.compare_engines)
    except (OSError, ValueError, RuntimeError, KeyError, TypeError, subprocess.SubprocessError) as exc:
        parser.exit(1, f"Benchmark failed: {exc}\n")


if __name__ == "__main__":
    main()
