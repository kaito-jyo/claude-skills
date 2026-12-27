---
name: secure-curl
description: Run curl requests that need HTTP Basic authentication without ever seeing the username or password. A local script reads the credentials from the secrets file, only sends them to allowed hosts, and redacts them from the output. Supports DEV / IT / ST environments. Use when a test step needs curl / an API call with Basic auth / 認証付きのcurl / 带认证的curl, and the credentials must not be shown to the AI.
---

# Secure curl

Runs an HTTP request with Basic credentials through `scripts/run-curl.ps1`. You choose the method, URL, headers and body, and refer to the credentials only by name. The script fills them in, checks the host, and returns the status code, headers and body with every secret masked.

## Rules

- **Run Basic-auth requests only through `run-curl.ps1`.** Never write a curl or `Invoke-WebRequest` command with credentials yourself, and never use `-u`, an `Authorization` header or `user:pass@` in a URL.
- **Never read, print, search or edit the secrets file** (`%USERPROFILE%\.secrets\web-login.env`), by any tool or command, and never ask the user for credentials. The script is the only thing that reads the file.
- **Don't modify `run-curl.ps1` to show more.** Don't remove its checks or redaction, and don't add debug output. If it blocks something the user needs, tell the user and let them decide.
- The output contains `<secret>NAME</secret>` and `<masked>` in place of values. Report them as they are, and never try to recover the value behind them.

## Names in the secrets file

The same file and naming as the `web-login` skill:

| Key | Meaning |
|---|---|
| `<SYSTEM>_<ENV>_<USER>_USER` | Basic auth username |
| `<SYSTEM>_<ENV>_<USER>_PASS` | Basic auth password |
| `<SYSTEM>_<ENV>_HOSTS` | Hosts these credentials may be sent to, comma-separated. `*.example.jp` matches any subdomain |

`ENV` is `DEV`, `IT` or `ST`. `<USER>` can be a test user code from web-login (e.g. `USER1`) or an API account code (e.g. `API`).

The user maintains this file. A missing key makes the script stop and name it; pass that on to the user.

## Running a request

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<this skill dir>\scripts\run-curl.ps1" -Auth <SYSTEM>_<ENV>_<USER> -Url <url> [options]
```

| Option | Use |
|---|---|
| `-Auth SYSA_IT_API` | Which credentials to use. Required |
| `-Url https://...` | Request URL. Required. Its host must be in `<SYSTEM>_<ENV>_HOSTS` |
| `-Method POST` | GET (default), POST, PUT, PATCH, DELETE, HEAD, OPTIONS |
| `-Header 'Content-Type: application/json'` | Extra headers. Separate several with `\|\|`: `-Header 'Content-Type: application/json\|\|Accept: application/json'`. Authorization and Cookie are refused |
| `-DataFile <path>` | Request body from a file. Preferred for JSON: write the body to a file in the scratchpad first, to avoid quoting problems |
| `-Data '<text>'` | Short request body inline |
| `-FollowRedirects` | Follow redirects. curl drops the credentials if a redirect changes host |
| `-AllowHttp` | Allow plain http. Basic credentials then travel unencrypted, so use it only when the user confirms the test server is http-only |
| `-Insecure` | Skip TLS certificate checks (self-signed test servers). Only when the user asks |
| `-MaxTime 60` / `-MaxBodyChars 20000` | Timeout in seconds / how much of the body to show |

Output:

```
REQUEST: POST https://it.example.jp/api/orders (auth: SYSA_IT_API)
CURL_EXIT: 0
STATUS: 201
--- response headers ---
...
--- response body (123 chars) ---
...
```

- `ERROR:` lines come from the script's checks: bad `-Auth` format, host not allowed, missing key, http without `-AllowHttp`. Nothing was sent.
- `CURL_EXIT` other than 0 is a curl error (DNS, timeout, TLS). See `CURL_ERROR`.

## Steps

1. **Pick system, environment and account.** Take them from the request; ask if any is missing. Never guess, and never switch to another environment.
2. **Build the request.** For a JSON body, write it to a scratchpad file and pass `-DataFile`.
3. **Run `run-curl.ps1`** and read the status code and body.
4. **Report** the status code and the parts of the body that matter. Say so if anything was masked that the user may need, e.g. a token issued by the server.

## What the script protects

- Credentials go to curl on stdin (`-K -`), so they are not on any command line.
- The request is refused unless the URL's host is listed for that system and environment.
- Masked in the output:
  - every value in the secrets file, as typed and in URL-encoded, JSON-escaped and HTML-escaped form
  - `user:pass` and its Base64 form
  - Authorization / Cookie / Set-Cookie values
  - JSON fields named like `token`, `access_token`, `password`, `secret`, `session_id`, `api_key`
- `-DataFile` may not point into the secrets folder.

Not covered: values the server derives in other ways (e.g. a password hashed or re-encoded differently), and personal data in the response. Tell the user if a response looks like it holds either.
