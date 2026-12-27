# <System name>

System code: `<SYSA>`. Never write usernames or passwords in this file.

## Environments

| ENV | Name | Login URL |
|---|---|---|
| DEV | 開発 | https://dev.example.jp/login |
| IT | 結合 | https://it.example.jp/login |
| ST | 総合 | https://st.example.jp/login |

## Users

| USER | Role / used for |
|---|---|
| ADMIN | Administrator |
| USER1 | General user (applicant) |
| USER2 | General user (approver) |

Secret names: `<SYSA>_<ENV>_<USER>_USER` / `<SYSA>_<ENV>_<USER>_PASS`.

## Login form

Same in all environments unless noted.

- Username field: `<role/name or selector>`
- Password field: `<role/name or selector>`
- Login button: `<role/name or selector>`

## Login succeeded when

`<URL contains /menu | title is "..." | element "..." is visible>`

## Logout

`<how to log out, or "none: clear cookies">`

## Notes

`<frames, extra steps such as a terms page, session timeout, anything environment-specific>`
