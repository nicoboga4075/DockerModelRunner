# Security Policy

## Scope

This policy applies to the scripts of this repository. Only the last version of the `main` branch is supported.

## Not in Scope

Docker Desktop, Docker Model Runner, the models, Docker Hub, Hugging Face, LLM Stats and skills.sh. Report a problem with one of them to its owner.

## What the app sends and keeps

| Where | What |
|---|---|
| `localhost:12434` | Your messages and the answers of the model. They are not written to disk by the app |
| Docker Hub, Hugging Face, LLM Stats | The names of the models you search or open, never your messages |
| skills.sh, through `npx skills` | The words you type in **Find skills**. The first search downloads the `skills` package from npm |
| `model-usage.json` | Token counts and dates for each model, on this PC only |

The app needs no account, no key and no administrator rights.

## Good to know

- Port 12434 gives the models to every program of your PC. Do not open it to your network.
- A skill is a set of instructions written by someone else. Read it before you install it.
- `-ExecutionPolicy Bypass` applies to that one launch only. Read the scripts before you run them.

## Reporting a Vulnerability

Do not open a public issue. Use **Security > Report a vulnerability** in this repository, with the steps to reproduce the problem. This is a personal project, so there is no guaranteed delay.
