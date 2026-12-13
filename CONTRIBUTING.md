# Contributing to Docker Model Runner

Thank you for your interest. This is a personal project: ideas and bug reports are welcome, but a pull request may be declined.

## Report a bug

Open an issue with your version of Windows, of PowerShell (`$PSVersionTable.PSVersion`) and of Docker Desktop, what you did and the message you saw. Remove personal information from screenshots. For a vulnerability, follow [SECURITY.md](SECURITY.md#reporting-a-vulnerability) instead.

## Propose a change

1. Open an issue first if the change is large.
2. Create a branch from `main`.
3. Follow the rules of [AGENTS.md](AGENTS.md#rules): they apply to people too.
4. Test in PowerShell 7 and in Windows PowerShell 5.1. There are no automated tests.
5. Open a pull request that says what changes for the user, with a screenshot if the window changes.

## Commit messages

An emoji from [gitmoji.dev](https://gitmoji.dev), then an English sentence in the imperative:

| Emoji | Use |
|---|---|
| ✨ | New feature |
| 🐛 | Bug fix |
| 💄 | Interface and style |
| 🍱 | Logos, icons and fonts |
| 📝 | Documentation |
