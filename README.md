# claude-skills

A collection of [Claude Code](https://claude.com/claude-code) skills.

Claude Code 用のスキル集です。

## Skills

| Skill | What it does | Requirements |
|---|---|---|
| [excel-evidence](skills/excel-evidence/) | Walks through a web flow, takes a full-length screenshot of each screen, and pastes them into an Excel workbook as test evidence. | Windows, desktop Excel, Playwright MCP |
| [web-login](skills/web-login/) | Logs in to a web system as a test user (per environment: DEV / IT / ST) without the AI seeing the username or password. Pairs with excel-evidence. | Playwright MCP with `--secrets` |
| [secure-curl](skills/secure-curl/) | Runs curl requests with HTTP Basic authentication without the AI seeing the credentials. Sends them only to allowed hosts and masks them in the output. | Windows, curl.exe, PowerShell 5.1+ |

Open a skill's folder for its details.

## Install

1. Download this repository: **Code → Download ZIP**, or `git clone`.
2. Copy the skill folders you want from `skills\` to `%USERPROFILE%\.claude\skills\`. On macOS/Linux, copy them to `~/.claude/skills/`.
   For example, you should end up with `%USERPROFILE%\.claude\skills\excel-evidence\SKILL.md`.
3. Restart Claude Code.

You only need to copy the skills you use.

### GitHub Copilot

GitHub Copilot also supports Agent Skills in the same `SKILL.md` format, so these skills work without changes in VS Code agent mode and Copilot CLI.

- Personal skills (all projects): copy them to `%USERPROFILE%\.copilot\skills\`. Copilot CLI does not read `%USERPROFILE%\.claude\skills\`, so copy them even if Claude Code already has them.
- Project skills: copy them to `.github\skills\` in the project.
- To check that a skill was picked up, run **Chat: Open Customizations** from the VS Code Command Palette.

MCP servers registered in Claude Code are not shared with Copilot. Register any MCP server a skill needs in Copilot as well (see the skill's README).

## License

MIT
