---
name: web-login
description: Log in to a web system with a username and password through Playwright MCP without ever seeing the credentials. The values come from a local secrets file and are typed by secret name. Supports several environments (DEV / IT / ST) and several test users per system. Use before an excel-evidence flow or any browser test that needs a logged-in session, or when the user asks to log in as a test user / ログインして / 用某个用户登录.
---

# Web login

Logs in to a web system as a named test user in a named environment. You never see or handle the real username or password.

## How the credentials stay hidden

- The user keeps the credentials in `%USERPROFILE%\.secrets\web-login.env` (dotenv format). Playwright MCP loads it with `--secrets <file>`.
- `browser_type` and `browser_fill_form` take a **secret name** as the text. Playwright types the real value in its place.
- Any real value that shows up in a tool response (snapshot, log, evaluate result) is replaced with `<secret>NAME</secret>`.

Rules:

- **Never read, print, copy, search or edit the secrets file**, by any tool or command. Permission rules block the obvious ways in; don't look for others. If you need to know whether a name exists, use the check in step 3.
- Type credentials **only** with `browser_type` or `browser_fill_form`. Never with `browser_run_code_unsafe`, `browser_evaluate` or `browser_press_key`: those do not substitute secrets and would type the name literally.
- Never read the value of a username or password field back (no `inputValue()`, no evaluate on the field).
- Never ask the user for the credentials and never accept them in chat. If the user pastes one, tell them not to, and don't repeat it.

## Names

Secret names follow `<SYSTEM>_<ENV>_<USER>_USER` and `<SYSTEM>_<ENV>_<USER>_PASS`, in upper case.

- `SYSTEM`: the system code from its reference file, e.g. `SYSA`.
- `ENV`: `DEV` (開発), `IT` (結合), `ST` (総合).
- `USER`: the user code from the reference file, e.g. `ADMIN`, `USER1`.

Example: `SYSA_IT_USER1_USER` / `SYSA_IT_USER1_PASS`.

## System reference files

One file per system in `references/<system>.md`, written from `references/_template.md`. It holds the system code, the login URL per environment, the user codes and what each is for, the login form locators, and how to tell that login worked. It never holds a username or password.

| System code | System | Reference |
|---|---|---|
| (none yet) | | |

To add a system, ask the user for the system code, the login URL of each environment, and the user codes with their roles. Work out the locators and the success check from a snapshot of the login page. Then write the file and add a row above.

## Steps

1. **Pick system, environment and user.** Take them from the request. If any of the three is missing, ask. Never guess, and never fall back to another environment.
2. **Open the login page.** Read the system's reference file, then `browser_navigate` to the login URL of that environment.
   - Switching users in the same environment: log out first if the reference file says how; otherwise clear the session with `browser_run_code_unsafe`: `await page.context().clearCookies()`. Then reload the login page.
   - Different environments have different hosts, so their sessions don't interfere.
3. **Type the credentials.** One `browser_fill_form` call with two textbox fields whose values are the secret names (`SYSA_IT_USER1_USER`, `SYSA_IT_USER1_PASS`), or two `browser_type` calls.
   - Check the tool response: the fill action shows `SECRET_<name>` when the name was found. If it shows the bare name instead, the secret is missing from the file. Stop. Clear the field, and tell the user which name to add. Never submit a form holding a literal secret name.
4. **Login screen evidence (optional).** If the login screen is part of the evidence, take the screenshot now, before submitting. Tell the user the username will be visible in it; the password field is masked.
5. **Submit.** Click the login button from the reference file.
6. **Check it worked** with the reference file's success check (URL, title or an element). If the page shows a login error, report the error text and stop. Don't retry with other users or environments.
7. **Hand over.** Continue with the requested flow, e.g. excel-evidence. Its flow script must start from the logged-in page and must not go back to the login URL.

## Notes

- Screenshots are images and are not redacted. A username shown on the login screen or in a page header ("○○様") stays in the screenshot and in any evidence workbook. Mention this when it applies.
- Secrets are loaded when Playwright MCP starts. After the user edits the secrets file, Claude Code must be restarted, or the MCP server reconnected with `/mcp`.
- For evidence, put the environment in the default file name: `evidence_<flow>_<ENV>.xlsx`.
