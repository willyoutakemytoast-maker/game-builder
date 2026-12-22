"""Run with: python -m unittest test_manager   (uses stand-in AIs, no accounts needed)"""
import json
import os
import stat
import sys
import tempfile
import threading
import time
import unittest
import urllib.error
import urllib.request
from pathlib import Path
from unittest import mock

import manager
import providers
from providers import AIError

PLAN = {"summary": "Two parts", "questions": [], "steps": [
    {"id": "1", "title": "Idea", "ai": "grok", "why": "bold", "instructions": "Have an idea", "needs": []},
    {"id": "2", "title": "Write", "ai": "claude", "why": "writer", "instructions": "Write it", "needs": ["1"]}]}


def step(i, ai="claude", needs=()):
    return {"id": i, "title": "t" + i, "ai": ai, "instructions": "x", "needs": list(needs)}


class PlanTests(unittest.TestCase):
    def test_finds_plan_in_chatter(self):
        text = "Sure {ok}\n```json\n" + json.dumps(PLAN) + "\n```"
        self.assertEqual(manager.find_plan(text), PLAN)
        with self.assertRaises(ValueError):
            manager.find_plan("no plan")

    def test_rejects_bad_plans(self):
        for steps in ([], "x", [step("1", "gemini")], [step("1"), step("1")], [step("1", needs="2")],
                      [step("1", needs="2"), step("2", needs="1")], [step(str(i)) for i in range(9)]):
            with self.assertRaises(ValueError):
                manager.check_steps(steps, ["claude"])


class FlowTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        for patch in (mock.patch.object(manager, "DATA", Path(temp.name)),
                      mock.patch.object(providers, "ask", self.ask)):
            patch.start()
            self.addCleanup(patch.stop)
        self.calls, self.broken, self.hold, self.plans = [], set(), threading.Event(), [json.dumps(PLAN)]
        self.hold.set()
        self.m = self.connected()

    def connected(self):
        m = manager.Manager()
        for ai in ("claude", "grok"):
            m.settings["ais"][ai].update(mode="auto", tested=True)
        return m

    def ask(self, ai, prompt, project=None, cancel=None, timeout=0):
        self.calls.append((ai, prompt))
        if "Reply with only this JSON" in prompt:
            return self.plans.pop(0) if len(self.plans) > 1 else self.plans[0]
        while not self.hold.wait(0.02):
            if cancel.is_set():
                raise providers.Cancelled()
        if ai in self.broken:
            raise AIError("broken")
        return "FINAL" if "Your team has finished" in prompt else f"answer from {ai}"

    def until(self, job, status):
        end = time.time() + 5
        while time.time() < end:
            with self.m.lock:
                if self.m.jobs[job]["status"] == status:
                    return self.m.jobs[job]
            time.sleep(0.01)
        self.fail(f"never became {status}: {self.m.jobs[job]}")

    def planned(self):
        job = self.m.create("Make a boss")
        return job, self.until(job, "plan_ready")

    def test_nothing_runs_before_approval_then_all_of_it_does(self):
        job, saved = self.planned()
        time.sleep(0.1)
        self.assertEqual(len(self.calls), 1)
        self.m.approve(job, saved["steps"])
        self.assertEqual(self.until(job, "done")["result"], "FINAL")
        self.assertEqual([c[0] for c in self.calls], ["claude", "grok", "claude", "claude"])
        self.assertIn("answer from grok", self.calls[2][1])
        self.assertEqual((manager.DATA / "jobs" / job / "result.md").read_text(), "FINAL")

    def test_bad_plan_is_retried_once(self):
        self.plans = ["nonsense", json.dumps(PLAN)]
        self.planned()
        self.assertEqual(len(self.calls), 2)

    def test_replan_passes_on_the_request(self):
        job, _ = self.planned()
        self.m.replan(job, "make it shorter")
        self.until(job, "plan_ready")
        self.assertIn("make it shorter", self.calls[-1][1])

    def test_failed_step_can_go_to_another_ai(self):
        self.broken = {"grok"}
        job, saved = self.planned()
        self.m.approve(job, saved["steps"])
        self.assertEqual(self.until(job, "stopped")["steps"][0]["status"], "failed")
        self.m.reassign(job, "1", "claude")
        self.m.resume(job)
        self.until(job, "done")

    def test_stop_and_continue(self):
        self.hold.clear()
        job, saved = self.planned()
        self.m.approve(job, saved["steps"])
        self.m.stop(job)
        self.assertEqual([s["status"] for s in self.until(job, "stopped")["steps"]], ["todo", "todo"])
        self.hold.set()
        self.m.resume(job)
        self.until(job, "done")

    def test_copy_and_paste_step(self):
        self.m.save_settings({"ai": "grok", "mode": "manual"})
        job, saved = self.planned()
        self.m.approve(job, saved["steps"])
        self.assertEqual(saved["steps"][0]["status"], "waiting")
        self.m.paste(job, "1", "pasted idea")
        self.until(job, "done")
        self.assertIn("pasted idea", self.calls[1][1])

    def test_closing_mid_job_keeps_it(self):
        self.hold.clear()
        job, saved = self.planned()
        self.m.approve(job, saved["steps"])
        for cancel in self.m.cancels.values():
            cancel.set()  # the old copy is gone
        self.m = self.connected()
        self.until(job, "stopped")
        self.hold.set()
        self.m.resume(job)
        self.until(job, "done")

    def test_only_this_page_can_use_it(self):
        server = manager.make_server(0)
        self.addCleanup(server.server_close)
        self.addCleanup(server.shutdown)
        threading.Thread(target=server.serve_forever, daemon=True).start()
        url = f"http://127.0.0.1:{server.server_address[1]}"
        token = manager.Handler.token

        def status(path, **headers):
            try:
                with urllib.request.urlopen(urllib.request.Request(url + path, headers=headers)) as r:
                    return r.status
            except urllib.error.HTTPError as e:
                e.close()
                return e.code
        self.assertEqual(status("/"), 200)
        self.assertEqual(status("/", Host="evil.example"), 403)
        self.assertNotEqual(status("/api/state"), 200)
        self.assertEqual(status("/api/state", **{"X-Manager-Token": token}), 200)


@unittest.skipIf(os.name == "nt", "uses Unix stand-in programs")
class ProviderTests(unittest.TestCase):
    """Stand-in programs check what each tool is really handed and sent back."""

    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.bin = Path(temp.name)
        patch = mock.patch.dict(os.environ, {"PATH": f"{self.bin}{os.pathsep}{os.environ['PATH']}",
                                             "OPENAI_API_KEY": "secret"})
        patch.start()
        self.addCleanup(patch.stop)

    def fake(self, name, code):
        path = self.bin / name
        path.write_text(f"#!{sys.executable}\nimport json,os,sys,time\na=sys.argv\n{code}\n")
        path.chmod(path.stat().st_mode | stat.S_IEXEC)

    def test_every_tool_round_trips_awkward_text(self):
        prompt = 'Quotes " \' & | %PATH% $(x)\nünïcode 🎮 -- end'
        self.fake("claude", "print(json.dumps({'result':sys.stdin.read()}))")
        self.fake("codex", "assert 'OPENAI_API_KEY' not in os.environ\n"
                           "open(a[a.index('-o')+1],'w').write(sys.stdin.read())\nprint('noise')")
        self.fake("grok", "print(json.dumps({'text':open(a[a.index('--prompt-file')+1]).read()}))")
        self.fake("agy", "print(a[a.index('-p')+1])")
        self.fake("hermes", "print(open(a[a.index('--query-file')+1]).read())")
        for ai in providers.AIS:
            with self.subTest(ai):
                self.assertEqual(providers.ask(ai, prompt), prompt)

    def test_problems_are_explained(self):
        self.fake("codex", "print('Error: Not logged in', file=sys.stderr); sys.exit(1)")
        self.fake("claude", "print(json.dumps({'is_error':True,'result':'You hit your limit'})); sys.exit(1)")
        self.fake("agy", "pass")
        for ai, words in (("chatgpt", "isn't signed in"), ("claude", "usage limit"), ("gemini", "empty answer")):
            with self.subTest(ai), self.assertRaisesRegex(AIError, words):
                providers.ask(ai, "hi")

    def test_cancel_stops_the_tool(self):
        self.fake("claude", "time.sleep(60)")
        cancel = threading.Event()
        threading.Timer(0.3, cancel.set).start()
        began = time.time()
        with self.assertRaises(providers.Cancelled):
            providers.ask("claude", "hi", cancel=cancel)
        self.assertLess(time.time() - began, 10)


if __name__ == "__main__":
    unittest.main()
