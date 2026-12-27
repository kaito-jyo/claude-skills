# web-login

This skill logs in to a web system with a username and password through Playwright MCP, and the AI never sees the credentials. It supports several environments (DEV / IT / ST) and several test users per system. Use it before [excel-evidence](../excel-evidence/) or any browser test that needs a logged-in session.

ユーザー名・パスワードを AI に見せずに、Playwright MCP で Web システムへ自動ログインします。開発・結合・総合の各環境と、複数のテストユーザーに対応しています。

## How it works

1. You keep the credentials in a local secrets file (dotenv format).
2. Playwright MCP loads that file with its `--secrets` option.
3. The AI types only a **secret name** such as `SYSA_IT_USER1_PASS`. Playwright replaces it with the real value in the browser.
4. If a real value appears in a tool response, it is replaced with `<secret>NAME</secret>` before the AI sees it.

## Setup

### 1. Create the secrets file

Create `%USERPROFILE%\.secrets\web-login.env` and edit it yourself. Name the entries `<SYSTEM>_<ENV>_<USER>_USER` and `<SYSTEM>_<ENV>_<USER>_PASS`:

```
SYSA_DEV_ADMIN_USER=...
SYSA_DEV_ADMIN_PASS=...
SYSA_IT_USER1_USER=...
SYSA_IT_USER1_PASS=...
```

Save it as UTF-8 without a BOM. Keep it outside any repository.

### 2. Start Playwright MCP with `--secrets`

```
claude mcp add playwright --scope user -- npx @playwright/mcp@latest --secrets "%USERPROFILE%\.secrets\web-login.env"
```

Replace `%USERPROFILE%` with your actual home path if your shell does not expand it. Restart Claude Code after this, and after every edit of the secrets file.

### 3. Block the AI from reading the file (Claude Code)

Add these rules to `%USERPROFILE%\.claude\settings.json`:

```json
{
  "permissions": {
    "deny": [
      "Read(~/.secrets/**)",
      "Edit(~/.secrets/**)",
      "Bash(*web-login.env*)",
      "PowerShell(*web-login.env*)",
      "Bash(*.secrets*)",
      "PowerShell(*.secrets*)"
    ]
  }
}
```

If the file already has a `permissions.deny` list, add the entries to it.

### 4. Describe each system

Copy `references/_template.md` to `references/<system>.md`. Fill in the system code, the login URL of each environment, the user codes and their roles, the login form locators, and how to tell that login worked. Then add a row to the table in `SKILL.md`. Never put usernames or passwords in this file. Claude Code can do this step for you from a snapshot of the login page.

## Usage

```
Log in to SYSA in the IT environment as USER1, then make Excel evidence of the order flow
```

If the environment or user is missing from the request, the AI asks rather than guessing.

## Limits

- **Screenshots are not redacted.** A username shown on the login screen or in a page header appears in screenshots and in the evidence workbook. Password fields are masked by the browser.
- **The deny rules are not a hard boundary.** They block the obvious ways to read the file. The skill also tells the AI never to read it, but a determined workaround could get past both.
- **Only the typing tools substitute secrets.** Credentials are typed with `browser_type` / `browser_fill_form`. `browser_run_code_unsafe` does not substitute them.

## Using with GitHub Copilot

The secret substitution and redaction work the same way in Copilot, because Playwright MCP does them. What differs is the protection around them and the setup. Not yet tested in Copilot.

### 1. Nothing blocks reading the secrets file (most important)

Copilot has no equivalent of the Claude Code deny rules above. Only the skill's instruction "never read the secrets file" protects the file. If the model ignores it, the credentials enter the chat and are sent to the model.

What you can do:

- **VS Code:**
  - Keep tool auto-approval off (no `chat.tools.autoApprove` or similar "YOLO" settings), so Copilot asks before it runs commands or reads files.
  - Reject any request to read the `.secrets` folder, and any command that mentions `web-login.env`.
  - Don't add the `.secrets` folder to the workspace.
- **Copilot CLI:**
  - Never use `--allow-all`, `--yolo` or `--allow-all-paths`. By default the CLI asks before it touches files outside the working folder, and `.secrets` is outside it. That prompt is your protection.
  - `--deny-tool` filters by command name (e.g. `shell(cat)`), not by file name, so it can't block every way to read the file.

### 2. Register Playwright MCP in Copilot, with `--secrets`

Copilot does not use the Claude Code registration.

- **VS Code:** run **MCP: Open User Configuration** from the Command Palette and add:

  ```json
  {
    "servers": {
      "playwright": {
        "command": "npx",
        "args": [
          "@playwright/mcp@latest",
          "--secrets", "C:\\Users\\<you>\\.secrets\\web-login.env"
        ]
      }
    }
  }
  ```

- **Copilot CLI:** add the same server under `mcpServers` in `%USERPROFILE%\.copilot\mcp-config.json`, or pass it with `--additional-mcp-config`.

Notes:

- Use an absolute path. Variables such as `%USERPROFILE%` may not be expanded in `args`. Write `\` as `\\` in JSON.
- If Claude Code and Copilot both run Playwright MCP on the same machine, they may share the default browser profile and fail with "profile in use". Add `--isolated` to one of them: it uses a temporary profile and does not keep sessions.

### 3. Restart the MCP server after editing the secrets file

Secrets are read only when Playwright MCP starts.

- **VS Code:** **MCP: List Servers** → playwright → **Restart**.
- **Copilot CLI:** start a new session.

Without a restart, newly added names are not found. The skill then reports the missing name and stops.

### 4. Where to put the skill

- **Personal (all projects):** `%USERPROFILE%\.copilot\skills\web-login\`. Copilot CLI does not read `%USERPROFILE%\.claude\skills\`.
- **One project:** `.github\skills\web-login\` in that project. The system reference files (with internal URLs) then go into the project's repository; make sure that is acceptable.
- **Sharing one copy with Claude Code:** keep a copy in each place, or create a directory link from `.copilot\skills\web-login` to `.claude\skills\web-login`.

### 5. The model may not follow the steps exactly

Copilot's models may follow the skill's instructions less strictly than Claude Code does. The Free plan picks the model automatically. Typical mistakes:

- **Typing with the wrong tool.** If the model uses `browser_run_code_unsafe` or a key-press tool instead of `browser_type` / `browser_fill_form`, the secret name itself (e.g. `SYSA_IT_USER1_PASS`) is typed and the login fails. This doesn't leak the password, but the flow breaks.
- **Not checking that the login worked** before going on to the screenshots.
- **Guessing the environment or user** instead of asking.

Try it first with an unimportant test user in DEV, and watch each step.

### 6. Screenshots are not redacted

As in Claude Code, a username shown on the login screen or in a page header ends up in screenshots and in the evidence workbook. With Copilot, those screenshots are also sent to the model it uses.

### 7. Where it can't be used

- **Copilot cloud agent on GitHub.com:** it runs on GitHub's Linux machines and cannot reach your local secrets file. Don't put credentials in the repository or in GitHub Secrets to make it work.
- **Business / Enterprise plans:** an administrator may have turned MCP servers off for your organization. Playwright MCP can't be used then.
- **Free plan:** a login-plus-screenshots flow takes many steps and can use up the monthly allowance quickly.
