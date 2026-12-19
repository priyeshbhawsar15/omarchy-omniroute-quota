import importlib.machinery
import importlib.util
import pathlib
import tempfile
import time
import unittest
from datetime import datetime, timezone
from unittest import mock

HELPER = pathlib.Path(__file__).resolve().parents[1] / "bin" / "omniroute-quota"
loader = importlib.machinery.SourceFileLoader("omniroute_quota", str(HELPER))
spec = importlib.util.spec_from_loader("omniroute_quota", loader)
helper = importlib.util.module_from_spec(spec)
loader.exec_module(helper)

CLAUDE_USAGE = """You are currently using your subscription to power your Claude Code usage

Current session: 5% used · 13m of 5h · resets Dec 19, 7:50pm (Asia/Kolkata)
Current week (all models): 3% used · day 1 of 7 · resets Dec 26, 4:30am (Asia/Kolkata)
"""


class ClaudeTest(unittest.TestCase):
    def test_reads_session_and_overall_weekly_lines(self):
        data = helper.build_claude(CLAUDE_USAGE, "Claude Pro")
        self.assertEqual(data["plan"], "Claude Pro")
        self.assertEqual(data["session"]["percent"], 95)
        self.assertEqual(data["weekly"]["percent"], 97)
        self.assertTrue(data["session"]["resetAt"].endswith("19:50:00+05:30"))
        self.assertTrue(data["weekly"]["resetAt"].endswith("04:30:00+05:30"))

    def test_model_scoped_week_does_not_replace_overall_week(self):
        text = "Current week (Opus): 99% used · resets Dec 26, 4am (UTC)\n" + CLAUDE_USAGE
        self.assertEqual(helper.build_claude(text)["weekly"]["percent"], 97)

    def test_exhausted_session(self):
        text = CLAUDE_USAGE.replace("5% used", "100% used")
        self.assertEqual(helper.build_claude(text)["session"]["status"], "exhausted")

    def test_report_without_limits_stays_unavailable(self):
        data = helper.build_claude("Usage is not available for API key sign-ins\n", "Unknown")
        self.assertEqual(data["session"]["status"], "unavailable")
        self.assertEqual(data["session"]["text"], "Data unavailable")
        self.assertIn("API key", data["session"]["resetIn"])

    def test_reset_rolls_into_next_year(self):
        now = datetime(2026, 12, 30, 12, tzinfo=timezone.utc)
        reset = helper.parse_claude_reset("Jan 2, 4am", "UTC", now)
        self.assertEqual((reset.year, reset.month, reset.day, reset.hour), (2027, 1, 2, 4))

    def test_time_only_reset_is_today_or_tomorrow(self):
        now = datetime(2026, 12, 19, 22, tzinfo=timezone.utc)
        self.assertEqual(helper.parse_claude_reset("11:30pm", "UTC", now).day, 19)
        self.assertEqual(helper.parse_claude_reset("1am", "UTC", now).day, 20)

    def test_unparseable_reset_keeps_percentage(self):
        data = helper.build_claude("Current session: 40% used · resets soon\n")
        self.assertEqual(data["session"]["percent"], 60)
        self.assertEqual(data["session"]["resetIn"], "Reset unavailable")


class CodexTest(unittest.TestCase):
    def test_windows_are_chosen_by_length_not_position(self):
        future = time.time() + 3600
        usage = {
            "plan_type": "plus",
            "rate_limit": {
                "primary_window": {"used_percent": 95, "limit_window_seconds": 604800, "reset_at": future},
                "secondary_window": {"used_percent": 91, "limit_window_seconds": 18000, "reset_at": future},
            },
        }
        data = helper.build_codex(usage)
        self.assertEqual(data["plan"], "ChatGPT Plus")
        self.assertEqual(data["fiveHour"]["percent"], 9)
        self.assertEqual(data["weekly"]["percent"], 5)

    def test_missing_window_is_unavailable(self):
        data = helper.build_codex({"plan_type": "plus", "rate_limit": {}})
        self.assertEqual(data["fiveHour"]["status"], "unavailable")


class CopilotTest(unittest.TestCase):
    def snapshot(self, percent, has_quota=True, unlimited=False):
        return {"percent_remaining": percent, "has_quota": has_quota, "unlimited": unlimited}

    def test_free_plan_falls_back_to_chat_allowance(self):
        user = {
            "access_type_sku": "free_limited_copilot",
            "quota_snapshots": {"premium_interactions": self.snapshot(0, has_quota=False), "chat": self.snapshot(80)},
            "quota_reset_date_utc": "2099-01-01T00:00:00.000Z",
        }
        data = helper.build_copilot(user)
        self.assertEqual(data["plan"], "Copilot Free")
        self.assertEqual(data["percent"], 80)
        self.assertTrue(data["detail"].startswith("Chat messages"))

    def test_premium_allowance_is_preferred(self):
        user = {
            "copilot_plan": "individual_pro",
            "quota_snapshots": {"premium_interactions": self.snapshot(0), "chat": self.snapshot(100)},
        }
        data = helper.build_copilot(user)
        self.assertEqual(data["status"], "exhausted")
        self.assertTrue(data["detail"].startswith("Premium requests"))

    def test_unlimited(self):
        data = helper.build_copilot({"quota_snapshots": {"premium_interactions": self.snapshot(None, unlimited=True)}})
        self.assertEqual(data["quotaText"], "Unlimited")


class AntigravityTest(unittest.TestCase):
    def test_tightest_bucket_is_shown(self):
        usage = {"status": "SUCCESS", "command": {"data": {"groups": [{"name": "Gemini Models", "buckets": [
            {"window": "weekly", "remaining_fraction": 0.4, "reset_time": "2099-01-08T00:00:00Z"},
            {"window": "5h", "remaining_fraction": 0.9, "reset_time": "2099-01-01T05:00:00Z"},
        ]}]}}}
        data = helper.build_antigravity(usage, "me@example.com")
        self.assertEqual(data["percent"], 40)
        self.assertEqual(data["tier"], "Gemini Models")
        self.assertTrue(data["detail"].startswith("5h 90% · wk 40%"))

    def test_empty_report_is_unavailable(self):
        self.assertEqual(helper.build_antigravity({"response": "Sign in first"})["status"], "unavailable")


class FetchDataTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        root = pathlib.Path(self.tmp.name)
        self.patches = [
            mock.patch.object(helper, "CONFIG_PATH", root / "config.json"),
            mock.patch.object(helper, "STATE_DIR", root / "state"),
            mock.patch.object(helper, "STATE_FILE", root / "state/state.json"),
        ]
        for patch in self.patches:
            patch.start()
        self.calls = []

    def tearDown(self):
        for patch in self.patches:
            patch.stop()
        self.tmp.cleanup()

    def providers(self, claude):
        def codex():
            self.calls.append("codex")
            return helper.build_codex({"plan_type": "plus", "rate_limit": {}})

        def copilot():
            raise helper.NotSignedIn("Not signed in to GitHub")

        def claude_fetch():
            self.calls.append("claude")
            return claude()

        return {
            "copilot": (copilot, helper.unavailable_copilot),
            "codex": (codex, helper.unavailable_codex),
            "claude": (claude_fetch, helper.unavailable_claude),
        }

    def good_claude(self):
        return helper.build_claude(CLAUDE_USAGE)

    def test_missing_sign_in_is_disabled_and_not_counted(self):
        with mock.patch.object(helper, "PROVIDERS", self.providers(self.good_claude)):
            state = helper.fetch_data(live_refresh=True)
        self.assertEqual(state["status"], "ok")
        self.assertEqual(state["totalActive"], 2)
        self.assertEqual(state["copilot"]["status"], "disabled")
        self.assertEqual(state["source"], "local-sign-in")

    def test_background_fetch_reuses_a_recent_reading(self):
        with mock.patch.object(helper, "PROVIDERS", self.providers(self.good_claude)):
            helper.fetch_data(live_refresh=True)
            self.calls.clear()
            helper.fetch_data(live_refresh=False)
        self.assertEqual(self.calls, [])

    def test_rate_limit_keeps_last_reading_and_backs_off(self):
        with mock.patch.object(helper, "PROVIDERS", self.providers(self.good_claude)):
            helper.fetch_data(live_refresh=True)

        def limited():
            raise helper.ProviderError("Rate limited by provider", transient=True, retry_after=300)

        with mock.patch.object(helper, "PROVIDERS", self.providers(limited)):
            state = helper.fetch_data(live_refresh=True)
            self.assertEqual(state["status"], "partial")
            self.assertEqual(state["claude"]["session"]["percent"], 95)
            self.assertTrue(state["claude"]["stale"])
            self.assertIn("claude", state["backoffUntil"])
            self.calls.clear()
            helper.fetch_data(live_refresh=True)
        self.assertNotIn("claude", self.calls)

    def test_permanent_failure_does_not_reuse_old_reading(self):
        with mock.patch.object(helper, "PROVIDERS", self.providers(self.good_claude)):
            helper.fetch_data(live_refresh=True)

        def rejected():
            raise helper.ProviderError("Sign-in rejected · sign in to the CLI again")

        with mock.patch.object(helper, "PROVIDERS", self.providers(rejected)):
            state = helper.fetch_data(live_refresh=True)
        self.assertEqual(state["claude"]["session"]["status"], "unavailable")


if __name__ == "__main__":
    unittest.main()
