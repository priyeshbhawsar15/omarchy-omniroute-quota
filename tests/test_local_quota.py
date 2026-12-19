import importlib.machinery
import importlib.util
import pathlib
import tempfile
import unittest
from datetime import datetime, timezone
from unittest import mock

HELPER = pathlib.Path(__file__).resolve().parents[1] / "bin" / "omniroute-quota"
loader = importlib.machinery.SourceFileLoader("omniroute_quota", str(HELPER))
spec = importlib.util.spec_from_loader("omniroute_quota", loader)
helper = importlib.util.module_from_spec(spec)
loader.exec_module(helper)

FUTURE = "2099-01-01T05:00:00+00:00"


def record(limits, **extra):
    return {"schemaVersion": 1, "limits": limits, "usageStatusText": "", "authHelpText": "", **extra}


CLAUDE = record(
    [
        {"label": "Session (5-hour)", "percent": 0.06, "resetsAt": FUTURE},
        {"label": "Opus Weekly", "title": "Opus Weekly", "percent": 0.95, "resetsAt": FUTURE},
        {"label": "Weekly (7-day)", "percent": 0.01, "resetsAt": FUTURE},
    ],
    tierLabel="Pro",
)

CLAUDE_USAGE = """You are currently using your subscription to power your Claude Code usage

Current session: 5% used · 13m of 5h · resets Dec 19, 7:50pm (Asia/Kolkata)
Current week (all models): 3% used · day 1 of 7 · resets Dec 26, 4:30am (Asia/Kolkata)
"""


class WindowTest(unittest.TestCase):
    def test_claude_reads_overall_windows_not_model_scoped_ones(self):
        data, signed_out = helper.build_claude(CLAUDE)
        self.assertFalse(signed_out)
        self.assertEqual(data["plan"], "Claude Pro")
        self.assertEqual(data["session"]["percent"], 94)
        self.assertEqual(data["weekly"]["percent"], 99)
        self.assertTrue(data["session"]["text"].startswith("94% · "))

    def test_codex_labels_and_model_windows(self):
        codex = record(
            [
                {"label": "5h window", "percent": 1.0, "resetsAt": FUTURE},
                {"label": "Weekly (7-day)", "title": "gpt-x Weekly", "percent": 0.2, "resetsAt": FUTURE},
                {"label": "Weekly (7-day)", "percent": 0.97, "resetsAt": FUTURE},
            ],
            tierLabel="Plus",
        )
        data, _ = helper.build_codex(codex)
        self.assertEqual(data["plan"], "ChatGPT Plus")
        self.assertEqual(data["fiveHour"]["status"], "exhausted")
        self.assertEqual(data["weekly"]["percent"], 3)

    def test_stale_limits_are_labelled(self):
        data, _ = helper.build_claude({**CLAUDE, "limitsStale": True})
        self.assertTrue(data["session"]["text"].endswith("(last known)"))

    def test_waiting_for_auth_is_disabled(self):
        data, signed_out = helper.build_codex(record([], usageStatusText="Waiting for auth"))
        self.assertTrue(signed_out)
        self.assertEqual(data["fiveHour"]["status"], "disabled")

    def test_failure_text_is_shown(self):
        data, signed_out = helper.build_claude(record([], usageStatusText="Claude limits unavailable"))
        self.assertFalse(signed_out)
        self.assertEqual(data["session"]["status"], "unavailable")
        self.assertEqual(data["session"]["resetIn"], "Claude limits unavailable")

    def test_missing_collector_is_disabled(self):
        data, signed_out = helper.build_claude({"missingCollector": True, "limits": []})
        self.assertTrue(signed_out)
        self.assertEqual(data["weekly"]["status"], "disabled")


class CopilotTest(unittest.TestCase):
    def test_monthly_allowance(self):
        data, _ = helper.build_copilot(record([{"label": "Monthly allowance", "percent": 0.25, "resetsAt": FUTURE}], tierLabel="Pro"))
        self.assertEqual(data["plan"], "Copilot Pro")
        self.assertEqual(data["percent"], 75)
        self.assertTrue(data["detail"].startswith("Monthly allowance · Resets in"))

    def test_plan_without_allowance_is_disabled_not_failed(self):
        data, signed_out = helper.build_copilot(record([], tierLabel="Pro"))
        self.assertFalse(signed_out)
        self.assertEqual(data["status"], "disabled")
        self.assertEqual(data["detail"], "No premium allowance on this plan")
        self.assertFalse(helper.unavailable(data))

    def test_refused_token(self):
        data, _ = helper.build_copilot(record([], usageStatusText="Sign-in expired"))
        self.assertEqual(data["status"], "unavailable")
        self.assertTrue(helper.unavailable(data))


class AntigravityTest(unittest.TestCase):
    def test_tightest_window_is_shown(self):
        agy = record(
            [
                {"label": "Session (5-hour)", "title": "Session", "percent": 0.1, "resetsAt": FUTURE},
                {"label": "Weekly (7-day)", "title": "Weekly", "percent": 0.6, "resetsAt": "2099-01-08T00:00:00+00:00"},
            ],
            accountName="me@example.com",
        )
        data, _ = helper.build_antigravity(agy)
        self.assertEqual(data["percent"], 40)
        self.assertEqual(data["tier"], "Gemini")
        self.assertEqual(data["account"], "me@example.com")
        self.assertTrue(data["detail"].startswith("5h 90% · wk 40% · "))


class ClaudeFallbackTest(unittest.TestCase):
    def test_report_becomes_collector_limits(self):
        limits = helper.claude_report_limits(CLAUDE_USAGE)
        data, _ = helper.build_claude(record(limits, tierLabel="Pro"))
        self.assertEqual(data["session"]["percent"], 95)
        self.assertEqual(data["weekly"]["percent"], 97)
        self.assertTrue(data["session"]["resetAt"].endswith("19:50:00+05:30"))

    def test_model_scoped_week_is_ignored(self):
        text = "Current week (Opus): 99% used · resets Dec 26, 4am (UTC)\n" + CLAUDE_USAGE
        self.assertEqual(helper.claude_report_limits(text)[1]["percent"], 0.03)

    def test_reset_rolls_into_next_year(self):
        now = datetime(2026, 12, 30, 12, tzinfo=timezone.utc)
        reset = helper.parse_claude_reset("Jan 2, 4am", "UTC", now)
        self.assertEqual((reset.year, reset.month, reset.day, reset.hour), (2027, 1, 2, 4))

    def test_time_only_reset(self):
        now = datetime(2026, 12, 19, 22, tzinfo=timezone.utc)
        self.assertEqual(helper.parse_claude_reset("11:30pm", "UTC", now).day, 19)
        self.assertEqual(helper.parse_claude_reset("1am", "UTC", now).day, 20)

    def test_fallback_runs_only_without_collector_limits(self):
        with mock.patch.object(helper, "claude_cli_limits", return_value=helper.claude_report_limits(CLAUDE_USAGE)) as cli:
            self.assertIs(helper.with_claude_fallback(CLAUDE), CLAUDE)
            cli.assert_not_called()
            filled = helper.with_claude_fallback(record([], usageStatusText="Claude limits unavailable"))
            self.assertEqual(filled["limitsSource"], "claude-cli")
            signed_out = record([], usageStatusText="Waiting for auth")
            self.assertIs(helper.with_claude_fallback(signed_out), signed_out)
            self.assertEqual(cli.call_count, 1)


class FetchDataTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        root = pathlib.Path(self.tmp.name)
        self.patches = [
            mock.patch.object(helper, "CONFIG_PATH", root / "config.json"),
            mock.patch.object(helper, "STATE_DIR", root / "state"),
            mock.patch.object(helper, "STATE_FILE", root / "state/state.json"),
            mock.patch.object(helper, "claude_cli_limits", return_value=[]),
        ]
        for patch in self.patches:
            patch.start()
        self.calls = []
        self.records = {
            "copilot": record([], usageStatusText="Waiting for auth"),
            "codex": record([{"label": "5h window", "percent": 0.5, "resetsAt": FUTURE}], tierLabel="Plus"),
            "claude": CLAUDE,
            "agy": {"missingCollector": True, "limits": []},
        }

    def tearDown(self):
        for patch in self.patches:
            patch.stop()
        self.tmp.cleanup()

    def run_collector(self, agent_id):
        self.calls.append(agent_id)
        return self.records[agent_id]

    def test_signed_out_cards_are_not_counted(self):
        with mock.patch.object(helper, "run_collector", self.run_collector):
            state = helper.fetch_data(live_refresh=True)
        self.assertEqual(state["status"], "ok")
        self.assertEqual(state["totalActive"], 2)
        self.assertEqual(state["source"], "omarchy-agent-usage")
        self.assertEqual(state["copilot"]["status"], "disabled")
        self.assertEqual(state["antigravityPro"]["status"], "disabled")

    def test_background_fetch_reuses_a_recent_reading(self):
        with mock.patch.object(helper, "run_collector", self.run_collector):
            helper.fetch_data(live_refresh=True)
            self.calls.clear()
            helper.fetch_data(live_refresh=False)
        self.assertEqual(self.calls, [])

    def test_failed_card_makes_partial_status(self):
        self.records["claude"] = record([], usageStatusText="Claude limits unavailable")
        with mock.patch.object(helper, "run_collector", self.run_collector):
            state = helper.fetch_data(live_refresh=True)
        self.assertEqual(state["status"], "partial")
        self.assertEqual(state["error"], "Unavailable: claude")

    def test_unreadable_record_does_not_hide_other_cards(self):
        self.records["codex"] = {"limits": "not-a-list"}
        with mock.patch.object(helper, "run_collector", self.run_collector):
            state = helper.fetch_data(live_refresh=True)
        self.assertEqual(state["claude"]["session"]["percent"], 94)
        self.assertEqual(state["codex"]["fiveHour"]["status"], "unavailable")


if __name__ == "__main__":
    unittest.main()
