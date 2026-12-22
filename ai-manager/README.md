# AI Manager

Give one job to a manager. It decides which of your AIs should do each part, shows you the plan, and
does the rest by itself once you approve. It is separate from the game and runs on your own PC.

## Start it

1. Install Python from https://www.python.org/downloads/ if you don't have it.
2. Double-click **Start AI Manager.bat**. A page opens in your browser. Keep the black window open while you use it.

## Connect your accounts (once)

Open **AI accounts**. For each AI: install its tool with the line shown, press **Sign in**, then **Test connection**.
If a tool you just installed still says "Tool not installed", close the black window and start again.

| AI | Tool it uses | What you need |
|---|---|---|
| Claude | Claude Code | A paid Claude plan |
| ChatGPT | Codex | A ChatGPT plan |
| Grok | Grok Build | SuperGrok or X Premium+ |
| Gemini | Antigravity | A Google account; paid Google AI plans get more use |
| Hermes | Hermes Agent | Hermes set up with a model |

If one won't connect, choose **Use copy and paste instead**. The manager writes the message and you paste the answer
back. At least one AI has to be connected properly, because the manager needs it.

You can edit "What the manager should use it for" under each AI. That is how the manager knows who is good at what.

## Good to know

- Nothing goes to the team before you approve. Making the plan does use one message to the manager's AI.
- **Cost:** API keys saved on your PC are hidden from Claude, ChatGPT, Grok and Gemini so they use your plan. If you
  turned on paid extra usage with one of those companies, that can still apply. Hermes charges however you set it up.
- The AIs hand back written answers. This program doesn't let them change your project folder.
- What you type, and any project files an AI reads, are sent to that AI's company.
- Jobs and results are saved in `data/jobs` and aren't uploaded to GitHub.

## For whoever works on the code

Python standard library only. `providers.py` runs each AI's tool, `manager.py` plans and runs jobs, `web/index.html` is
the page. Tests: `python -m unittest test_manager`.
