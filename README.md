# Docker Model Runner

A Windows desktop app to choose, download and chat with the local AI models of [Docker Model Runner](https://docs.docker.com/ai/model-runner/). It is written in PowerShell and WPF, with nothing to build or install besides Docker Desktop.

This is a personal project. It is not made or endorsed by Docker.

![The main window, with the models on the left and a conversation on the right](docs/chat.png)

## What it does

- **Chat** with a model that runs on your PC: your messages go to `localhost` only.
- **Add a model**: search the `ai` catalog of Docker Hub and see only the versions that fit this PC, with a recommended one.
- **See what your PC can take**: memory and disk gauges, and the share that each model uses.
- **Stop the models**: Docker keeps a model in memory for a few minutes after its last answer. The square button next to **Your models** unloads it at once, to free the memory; it stays on the PC, and the next message loads it again.
- **Manage your models**: show the list in large with the button next to **Your models**, then chat with a model, read its details or remove it to free some space. The app asks before it removes one.
- **Read the details of a model**: parameters, context, languages, license, links to Docker Hub and Hugging Face.
- **Compare models**: the [LLM Stats](https://llm-stats.com) ranking, searchable by model or company, with the models that can run on this PC, and the capabilities of each model in stars: reasoning, math, code, text, agents, images, tools and long texts. Its model card also tells whether it handles voice, audio/music, video and design.
- **Follow your usage**: tokens of the session and in total, last use, and what the same tokens would cost with Claude.
- **Find skills** for coding agents on [skills.sh](https://skills.sh). The app only searches, it installs nothing.

![The details of a model, with its capabilities and the usage in the app](docs/details.png)

## Requirements

| Need | For |
|---|---|
| Windows 10 or 11 | The window |
| PowerShell 7 or Windows PowerShell 5.1 | Running the scripts, both are supported |
| [Docker Desktop](https://www.docker.com/products/docker-desktop/) with Docker Model Runner | The models |
| [Node.js](https://nodejs.org), optional | **Find skills**, which calls `npx skills` |

The app talks to the models on port 12434. Turn it on once:

```powershell
docker desktop enable model-runner --tcp 12434
```

## Run

```powershell
git clone https://github.com/nicoboga4075/DockerModelRunner.git
cd DockerModelRunner
pwsh -NoProfile -ExecutionPolicy Bypass -File .\model-runner-app.ps1
```

With Windows PowerShell 5.1, replace `pwsh` with `powershell`. With Node.js, `npm start` (or `npm run start:ps5`) runs the same command. The app starts Docker Desktop if it is closed. A second launch brings the open window to the front.

### Desktop shortcut

Run this in the folder of the project:

```powershell
$link = (New-Object -ComObject WScript.Shell).CreateShortcut("$([Environment]::GetFolderPath('Desktop'))\Docker Model Runner.lnk")
$link.TargetPath = (Get-Command pwsh).Source
$link.Arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$PWD\model-runner-app.ps1`""
$link.IconLocation = "$PWD\assets\docker-desktop.ico,0"
$link.Save()
```

## Files

| File | Role |
|---|---|
| `model-runner-app.ps1` | The window, the chat and the downloads |
| `model-details.ps1` | Hardware, model cards, ranking, capabilities and skills |
| `common.ps1` | Starts Docker Desktop and turns errors into clear sentences |
| `window.ps1` | Sharp display, single window, status icons |
| `assets/` | Poppins font, logos and icons |

The app writes two files next to the scripts, both ignored by Git: `llm-stats.json` (the ranking of the day) and `model-usage.json` (your token counts).

## Where the data comes from

| Data | Source |
|---|---|
| Models and versions | Docker Hub, public API |
| Model cards | Docker Hub and Hugging Face, public APIs |
| Ranking, capabilities and prices | [LLM Stats](https://llm-stats.com), read at most once a day |
| Skills | [skills.sh](https://skills.sh) |

The cost with Claude is an estimate, from the prices listed by LLM Stats.

## Credits

- Logos provided by [Logo.dev](https://logo.dev), except Tencent, from [LobeHub Icons](https://github.com/lobehub/lobe-icons) (MIT, [license](assets/logos/LICENSE.txt)), and Docker, whose logo is the one of Docker Desktop.
- Font: [Poppins](https://fonts.google.com/specimen/Poppins) (SIL Open Font License, [license](assets/fonts/OFL.txt)).
- Logos and names are trademarks of their owners. They only identify the companies and services.

## License

The code is under the [MIT License](LICENSE). It does not cover the font and the logos, see [Credits](#credits).

## More

[SECURITY.md](SECURITY.md) | [CONTRIBUTING.md](CONTRIBUTING.md) | [AGENTS.md](AGENTS.md)
