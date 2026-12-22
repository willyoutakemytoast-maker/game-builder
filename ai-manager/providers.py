"""How the manager talks to each AI, using that company's own sign-in tool.

Everything runs read-only: the AIs can answer, search the web and (where
supported) read the project folder, but this program never lets them change it.
"""
import json
import os
import shutil
import signal
import subprocess
import tempfile
import time
from pathlib import Path

WINDOWS = os.name == "nt"
TIMEOUT_SECONDS = 30 * 60
# Windows refuses command lines longer than about 32,000 characters.
MAX_ARGUMENT_CHARS = 30000

# With one of these set, a tool may bill per use instead of using the plan.
API_KEY_VARIABLES = (
    "ANTHROPIC_API_KEY", "ANTHROPIC_AUTH_TOKEN", "OPENAI_API_KEY", "CODEX_API_KEY",
    "XAI_API_KEY", "GROK_CODE_XAI_API_KEY", "GEMINI_API_KEY", "GOOGLE_API_KEY",
)

AIS = {
    "claude": {
        "name": "Claude",
        "command": "claude",
        "reads_project": True,
        "login": ["auth", "login"],
        "install": "irm https://claude.ai/install.ps1 | iex",
        "plan": "Uses your Claude plan through Claude Code.",
        "strengths": "Writing and reviewing code, long careful writing, checking other work for mistakes.",
    },
    "chatgpt": {
        "name": "ChatGPT",
        "command": "codex",
        "reads_project": True,
        "login": ["login"],
        "install": "irm https://chatgpt.com/codex/install.ps1 | iex",
        "plan": "Uses your ChatGPT plan through Codex.",
        "strengths": "Writing code, brainstorming, planning, general questions.",
    },
    "grok": {
        "name": "Grok",
        "command": "grok",
        "reads_project": True,
        "login": ["login"],
        "install": "irm https://x.ai/cli/install.ps1 | iex",
        "plan": "Uses SuperGrok or X Premium+ through Grok Build.",
        "strengths": "Current events and posts on X, bold ideas, a blunt second opinion, code.",
    },
    "gemini": {
        "name": "Gemini",
        "command": "agy",
        "reads_project": False,
        "login": [],
        "install": "irm https://antigravity.google/cli/install.ps1 | iex",
        "plan": "Uses your Google account through Antigravity, Google's tool for personal plans.",
        "strengths": "Web research, comparing sources, summarizing long material.",
    },
    "hermes": {
        "name": "Hermes",
        "command": "hermes",
        "reads_project": False,
        "login": ["model"],
        "install": "iex (irm https://hermesagent.com/install.ps1)",
        "plan": "Uses whichever model you chose inside Hermes. If that is a pay-per-use key, it costs money.",
        "strengths": "Research, coordination notes, an independent second review.",
    },
}


class AIError(Exception):
    """A problem worth showing to the user in plain words."""


class Cancelled(Exception):
    pass


def find(ai):
    command = AIS[ai]["command"]
    found = shutil.which(command)
    if found:
        return found
    # A tool installed after this program started is not on our PATH yet.
    home, local = Path.home(), Path(os.environ.get("LOCALAPPDATA", Path.home()))
    folders = [
        home / ".local" / "bin", home / ".grok" / "bin", local / "agy" / "bin",
        local / "Programs" / "OpenAI" / "Codex" / "bin", local / "hermes" / "bin",
        Path(os.environ.get("APPDATA", home)) / "npm",
    ]
    return shutil.which(command, path=os.pathsep.join(map(str, folders)))


def _environment(ai):
    env = dict(os.environ, NO_COLOR="1", PYTHONUTF8="1")
    if ai != "hermes":  # Hermes manages its own keys
        for name in API_KEY_VARIABLES:
            env.pop(name, None)
    return env


def open_login(ai):
    """Open a normal terminal window where the user signs in themselves."""
    program = find(ai)
    if not program:
        raise AIError(f"{AIS[ai]['name']}'s tool isn't installed on this computer yet.")
    if not WINDOWS:
        raise AIError("Open a terminal and run: " + " ".join([AIS[ai]["command"], *AIS[ai]["login"]]))
    subprocess.Popen([program, *AIS[ai]["login"]], env=_environment(ai), cwd=str(Path.home()),
                     creationflags=subprocess.CREATE_NEW_CONSOLE)


def _command(ai, program, prompt, prompt_file, answer_file, project):
    """Return (arguments, whether the prompt goes in through standard input)."""
    if ai == "claude":
        tools = "WebSearch,Read,Grep,Glob" if project else "WebSearch"
        return [program, "-p", "--output-format", "json", "--tools", tools, "--allowedTools", tools,
                "--strict-mcp-config", "--no-session-persistence"], True
    if ai == "chatgpt":
        return [program, "exec", "--skip-git-repo-check", "--ephemeral", "-s", "read-only",
                "--color", "never", "-o", str(answer_file), "-"], True
    if ai == "grok":
        tools = "web_search,read_file,grep,list_dir" if project else "web_search"
        return [program, "--no-auto-update", "--prompt-file", str(prompt_file), "--verbatim",
                "--output-format", "json", "--tools", tools, "--deny", "MCPTool"], False
    if ai == "gemini":
        if len(prompt) > MAX_ARGUMENT_CHARS:
            raise AIError("This step has too much text for Gemini's tool. Give the step to another AI and retry.")
        return [program, "--output-format", "text", "-p", prompt], False
    if ai == "hermes":
        return [program, "chat", "-Q", "--query-file", str(prompt_file), "--toolsets", "web",
                "--source", "tool"], False
    raise AIError(f"Unknown AI: {ai}")


def _stop(process):
    """Stop a tool we started, along with anything it started."""
    if WINDOWS:
        subprocess.run(["taskkill", "/T", "/F", "/PID", str(process.pid)], capture_output=True)
    else:
        try:
            os.killpg(process.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
    process.wait(timeout=15)


def _explain(ai, detail):
    name, text = AIS[ai]["name"], detail.lower()
    tail = detail.strip()[-600:]
    if any(w in text for w in ("not logged in", "not authenticated", "unauthorized", "please log in",
                               "sign in", "log in", "/login", "401")):
        reason = f"{name} isn't signed in. Open AI accounts and choose Sign in."
    elif any(w in text for w in ("usage limit", "rate limit", "quota", "hit your limit", "429")):
        reason = f"{name} has reached a usage limit on your plan. Wait for it to reset, or give the step to another AI."
    else:
        reason = f"{name}'s tool stopped with a problem."
    return f"{reason}\n\n{tail}" if tail else reason


def _read_answer(ai, code, stdout, stderr, answer_file):
    if ai in ("claude", "grok"):
        try:
            data = json.loads(stdout)
        except ValueError:
            data = None
        if isinstance(data, dict):
            answer = data.get("result" if ai == "claude" else "text") or ""
            if code or data.get("is_error"):
                raise AIError(_explain(ai, answer or stderr or stdout))
        else:
            if not code:
                raise AIError(f"{AIS[ai]['name']} sent back something this program couldn't read.\n\n{stdout[-600:]}")
            answer = ""
    elif ai == "chatgpt":
        answer = answer_file.read_text("utf-8", "replace") if answer_file.exists() else ""
    else:
        answer = stdout
    if code:
        raise AIError(_explain(ai, stderr or stdout))
    if not answer.strip():
        raise AIError(_explain(ai, stderr) if stderr.strip() else f"{AIS[ai]['name']} sent back an empty answer.")
    return answer.strip()


def ask(ai, prompt, project=None, cancel=None, timeout=TIMEOUT_SECONDS):
    """Send one message and return the answer. Raises AIError or Cancelled."""
    program = find(ai)
    if not program:
        raise AIError(f"{AIS[ai]['name']}'s tool isn't installed on this computer yet.")
    project = project if AIS[ai]["reads_project"] else None
    with tempfile.TemporaryDirectory(prefix="ai-manager-", ignore_cleanup_errors=True) as temp:
        temp = Path(temp)
        prompt_file, answer_file = temp / "prompt.txt", temp / "answer.txt"
        prompt_file.write_text(prompt, "utf-8")
        empty = temp / "work"
        empty.mkdir()
        arguments, use_stdin = _command(ai, program, prompt, prompt_file, answer_file, project)
        extra = {"creationflags": subprocess.CREATE_NO_WINDOW} if WINDOWS else {"start_new_session": True}
        # Files, not pipes: a leftover background process can't leave us waiting.
        with open(prompt_file if use_stdin else os.devnull, "rb") as stdin, \
                open(temp / "out", "wb") as out, open(temp / "err", "wb") as err:
            try:
                process = subprocess.Popen(arguments, stdin=stdin, stdout=out, stderr=err,
                                           cwd=str(project or empty), env=_environment(ai), **extra)
            except OSError as problem:
                raise AIError(f"Couldn't start {AIS[ai]['name']}'s tool: {problem}")
            deadline = time.monotonic() + timeout
            while process.poll() is None:
                if cancel is not None and cancel.is_set():
                    _stop(process)
                    raise Cancelled()
                if time.monotonic() > deadline:
                    _stop(process)
                    raise AIError(f"{AIS[ai]['name']} took longer than {timeout // 60} minutes, so it was stopped.")
                time.sleep(0.1)
        stdout = (temp / "out").read_text("utf-8", "replace")
        stderr = (temp / "err").read_text("utf-8", "replace")
        return _read_answer(ai, process.returncode, stdout, stderr, answer_file)
