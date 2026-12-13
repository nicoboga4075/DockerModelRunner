# Docker Model Runner: guide for coding agents

## Stack

PowerShell and WPF on Windows. No build step, no package to install.

## Commands

```powershell
# Run
pwsh -NoProfile -ExecutionPolicy Bypass -File .\model-runner-app.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\model-runner-app.ps1

# Check the syntax of every script: prints nothing when all is well
Get-ChildItem *.ps1 | ForEach-Object { $e = $null; [void][Management.Automation.Language.Parser]::ParseFile($_.FullName, [ref]$null, [ref]$e); $e }
```

## Architecture

- `model-runner-app.ps1` holds the XAML, then the functions, then the events. Slow work runs in a background runspace (`Start-Work`) and answers through a queue that `Receive-Message` reads on the window thread.
- `model-details.ps1` holds the script blocks that read the hardware, the model cards, the ranking and the skills. They answer with `Send`.
- `$companies` links the name of a model to the logo of its designer, in `assets/logos/<name>.png`. The first pattern that matches wins.
- `Resolve-Problem` in `common.ps1` turns an error into a sentence and a kind. `Get-StatusGlyph` in `window.ps1` gives the icon of each kind.

## Rules

- Every change must work in PowerShell 7 **and** Windows PowerShell 5.1.
- Scripts are plain ASCII with CRLF line endings. PowerShell 5.1 misreads accents and symbols in a file without a BOM: write symbols as `[char]0x2026` or `&#x2026;`.
- Never block the window thread: `docker` and the network go through `Start-Work`.
- Use paths relative to `$PSScriptRoot` only, so that the folder can be moved.
- The interface is in plain English, with Poppins and an icon from Segoe Fluent Icons next to each action and status.
- An error message says what happened and what to do next.
- `common.ps1` and `window.ps1` are also in the [OpenWebUI](https://github.com/nicoboga4075/OpenWebUI) repository: apply a fix in both.
- Keep the name of LLM Stats and the link to llm-stats.com visible wherever its data is shown: its terms of service ask for it. Read the public ranking page at most once a day, never the `/api/` addresses that its `robots.txt` forbids.
- Never commit `llm-stats.json` or `model-usage.json`: the first is a cache, the second is personal.

## Before a commit

- Start the app, send a message, open **Details**, search a model, then close the window.
- Test a failure too: a wrong model name, or no Internet connection.
- Do it in both versions of PowerShell.
- Commit messages start with an emoji from [gitmoji.dev](https://gitmoji.dev), then an English sentence in the imperative.
