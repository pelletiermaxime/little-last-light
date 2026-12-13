import io
import json
from pathlib import Path
import tempfile
import unittest
from contextlib import redirect_stdout

from scripts.benchmark import parse_run, show, summarize


def report(quality="high"):
    env = dict(qualities=[quality], scenarios=["mixed_100"], seed=472, step_hz=60,
               mode="native", frames=360, warmup=120, cpu="cpu", gpu="gpu",
               viewport="1152×648", window="1280×720", revision="tag", harness="test")
    row = dict(quality=quality, scenario="mixed_100", frames=360, viewport=env["viewport"],
               median_ms=2, p95_ms=3, p99_ms=4, frames_over_18ms=0, median_draw_calls=10,
               static_mib=None, video_mib=30)
    return {"environment": env, "runs": [[row]]}


class BenchmarkTest(unittest.TestCase):
    def test_log_requires_completion(self):
        sample = report()
        log = ("Godot Engine\nRENDER_ENVIRONMENT " + json.dumps(sample["environment"])
               + "\nRENDER_BENCHMARK " + json.dumps(sample["runs"][0][0]) + "\n")
        with self.assertRaisesRegex(ValueError, "Incomplete"):
            parse_run(log)
        self.assertEqual(parse_run(log + "RENDER_BENCHMARK_COMPLETE\n"),
                         (sample["environment"], sample["runs"][0]))

    def test_median_across_runs_and_unsupported_monitor(self):
        sample = report()
        row = sample["runs"][0][0]
        sample["runs"].extend([[dict(row, p95_ms=n)] for n in (99, 4)])
        result = summarize(sample)["high", "mixed_100"]
        self.assertEqual(result["p95_ms"], 4)
        self.assertIsNone(result["static_mib"])

    def test_incomplete_or_resized_run_is_invalid(self):
        for rows in [[], [dict(report()["runs"][0][0], viewport="changed")],
                     report()["runs"][0] * 2]:
            with self.assertRaises(ValueError):
                summarize(dict(report(), runs=[rows]))

    def test_combat_timings_and_legacy_reports(self):
        sample = report()
        row = sample["runs"][0][0]
        self.assertIsNone(summarize(sample)["high", "mixed_100"]["activation_ms"])
        row.update(scenario="flare_500", activation_ms=[3, 5, 4, 6], max_ms=12)
        sample["environment"]["scenarios"] = ["flare_500"]
        sample["runs"].append([dict(row, activation_ms=[1, 9, 10, 12], max_ms=16)])
        result = summarize(sample)["high", "flare_500"]
        self.assertEqual(result["activation_ms"], 7)
        self.assertEqual(result["max_ms"], 14)
        self.assertEqual(row["activation_ms"], [3, 5, 4, 6])

    def test_compare_refuses_different_conditions(self):
        for field, value in [("mode", "cpu"), ("gpu", "other"), ("warmup", 12),
                             ("seed", 1), ("step_hz", 30), ("harness", "other")]:
            with self.subTest(field=field), self.assertRaises(ValueError):
                other = report()
                other["environment"][field] = value
                show(report(), other)
        with self.assertRaises(ValueError):
            show(report(), report("low"))

    def test_engine_comparison_is_explicit_and_still_checks_conditions(self):
        old, new = report(), report()
        old["environment"]["godot"] = "4.7.2"
        with self.assertRaisesRegex(ValueError, "both Godot versions"):
            show(new, old, compare_engines=True)
        new["environment"]["godot"] = "4.8"
        with self.assertRaisesRegex(ValueError, "godot"):
            show(new, old)
        with tempfile.TemporaryDirectory() as tmp, redirect_stdout(io.StringIO()) as output:
            html = Path(tmp) / "result.html"
            show(new, old, html, compare_engines=True)
            self.assertIn("Godot 4.7.2 → 4.8", output.getvalue())
            self.assertIn("Before (Godot 4.7.2)", html.read_text())
            self.assertIn("After (Godot 4.8)", html.read_text())
        new["environment"]["harness"] = "other"
        with self.assertRaisesRegex(ValueError, "harness"):
            show(new, old, compare_engines=True)

    def test_pre_quality_baseline_and_signed_delta(self):
        old = report("legacy")
        old["runs"][0][0]["median_ms"] = 3
        with redirect_stdout(io.StringIO()) as output:
            show(report(), old)
        self.assertIn("-1.000", output.getvalue())

    def test_standalone_report_embeds_data_as_text(self):
        with tempfile.TemporaryDirectory() as tmp, redirect_stdout(io.StringIO()):
            html = Path(tmp) / "result.html"
            show(report(), report(), html, ("</script>", "new"))
            text = html.read_text(encoding="utf-8")
            self.assertEqual(text.count("</script>"), 1)
            self.assertNotIn("/*DATA*/", text)
            self.assertIn("mixed_100", text)
