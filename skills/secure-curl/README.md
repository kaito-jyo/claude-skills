# secure-curl

This skill lets an AI agent run curl requests that need HTTP Basic authentication, without the agent ever seeing the username or password. It uses the same secrets file and DEV / IT / ST naming as [web-login](../web-login/).

Basic 認証が必要な curl を、ユーザー名・パスワードを AI に見せずに AI に実行させるスキルです。

## How it works

The agent never writes the credentials. It calls `scripts/run-curl.ps1` with the name of the credentials and the request:

```powershell
run-curl.ps1 -Auth SYSA_IT_API -Url https://it.example.jp/api/orders -Method POST -Header 'Content-Type: application/json' -DataFile body.json
```

The script then:

1. Reads `SYSA_IT_API_USER` / `SYSA_IT_API_PASS` from the local secrets file.
2. Refuses the request unless the URL's host is listed in `SYSA_IT_HOSTS`. This stops credentials from being sent anywhere else.
3. Passes the credentials to `curl.exe` on stdin (`-K -`), so they never appear on a command line.
4. Returns the status code, response headers and body, with secrets masked:
   - every value in the secrets file, as typed and in URL-encoded, JSON-escaped and HTML-escaped form
   - `user:pass` and its Base64 form
   - Authorization, Cookie and Set-Cookie values
   - JSON fields named like `token`, `access_token`, `password`, `secret`, `session_id` or `api_key`

## Setup

### 1. Add the credentials and allowed hosts to the secrets file

Use `%USERPROFILE%\.secrets\web-login.env`, the same file as web-login, and edit it yourself:

```
SYSA_IT_API_USER=...
SYSA_IT_API_PASS=...
SYSA_IT_HOSTS=it.example.jp,api-it.example.jp
```

- `<SYSTEM>_<ENV>_HOSTS` is required: without it the script sends nothing. `*.example.jp` matches any subdomain.
- Save the file as UTF-8 without a BOM, and keep it outside any repository.
- Another file can be given with `-SecretsFile`.

### 2. Block the AI from reading the file and changing the script (Claude Code)

Add these rules to `%USERPROFILE%\.claude\settings.json`. If you already added the web-login rules, add only the last one:

```json
{
  "permissions": {
    "deny": [
      "Read(~/.secrets/**)",
      "Edit(~/.secrets/**)",
      "Bash(*web-login.env*)",
      "PowerShell(*web-login.env*)",
      "Bash(*.secrets*)",
      "PowerShell(*.secrets*)",
      "Edit(~/.claude/skills/secure-curl/scripts/**)"
    ]
  }
}
```

The last rule stops the agent from editing `run-curl.ps1` to print the real values. To update the script yourself, remove the rule first.

### 3. Requirements

Windows with `curl.exe`, which comes with Windows 10 1803 and later, and Windows PowerShell 5.1 or later.

## Usage

```
On SYSA in the IT environment, use the API account to POST this JSON to /api/orders and tell me the status code
```

If the system, environment or account is missing from the request, the agent asks rather than guessing.

## Script options

| Option | Use |
|---|---|
| `-Auth SYSA_IT_API` | Which credentials to use (required) |
| `-Url https://...` | Request URL (required). Its host must be in `<SYSTEM>_<ENV>_HOSTS` |
| `-Method` | GET (default), POST, PUT, PATCH, DELETE, HEAD, OPTIONS |
| `-Header 'A: 1\|\|B: 2'` | Extra headers, separated by `\|\|`. Authorization and Cookie are refused |
| `-DataFile <path>` / `-Data '<text>'` | Request body. A file is easier for JSON. Files from the secrets folder are refused |
| `-FollowRedirects` | Follow redirects. curl drops the credentials if a redirect changes host |
| `-AllowHttp` | Allow plain http. Credentials then travel unencrypted |
| `-Insecure` | Skip TLS certificate checks (self-signed test servers) |
| `-MaxTime` / `-MaxBodyChars` | Timeout in seconds (60) / body characters shown (20000) |

## Limits

- **Masking matches known values only.** A value the server transforms in another way (e.g. a hash) is not recognised. A token the server issues is masked only when it arrives in a Set-Cookie header or a JSON field with a token-like name.
- **Personal data in responses is not masked.**
- **The deny rules are not a hard boundary.** They block the obvious ways to read the secrets file or change the script. The skill also tells the agent never to do either, but a determined workaround could get past both.

## Using with GitHub Copilot

The script is plain PowerShell, so it works the same in VS Code agent mode and Copilot CLI. Not yet tested in Copilot.

1. **Install.** Copy this folder to `%USERPROFILE%\.copilot\skills\secure-curl\`. Copilot CLI does not read `%USERPROFILE%\.claude\skills\`.
2. **No deny rules.** Copilot has no equivalent of the Claude Code rules above. Only the skill's instructions stop the agent from reading the secrets file or changing `run-curl.ps1`. Keep tool auto-approval off, and check each command before you approve it:
   - Approve `run-curl.ps1` calls.
   - Reject anything that reads the `.secrets` folder, mentions `web-login.env`, or edits `run-curl.ps1`.
   - Reject curl or `Invoke-WebRequest` commands with `-u`, an `Authorization` header or `user:pass@` in the URL.
3. **Copilot CLI.** Never use `--allow-all`, `--yolo` or `--allow-all-paths`. The prompt before touching files outside the working folder is part of your protection.
4. **The model may not follow the steps exactly.** It may try plain curl instead of the script, or guess the environment. Try it first in DEV with an unimportant account.
5. **Responses go to the model.** Masked values stay masked, but everything else in a response, including any personal data, is sent to the model Copilot uses.
6. **Copilot cloud agent on GitHub.com** cannot reach your local secrets file. Don't put credentials in the repository or in GitHub Secrets to make it work.
