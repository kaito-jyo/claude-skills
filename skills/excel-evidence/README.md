# excel-evidence

This skill walks through the screens of a web flow and takes a full-length screenshot of each one. Then it pastes the screenshots into an Excel workbook to use as test evidence.

Web画面を順に操作して各画面の全体スクリーンショットを撮り、Excel のエビデンスに貼り付けます。

## Workbook format

- The sheet contains images only, with no captions.
- Images are stacked top to bottom in screen order. The first image starts at row 2, with one blank row between images.
- If the file does not exist, it is created. If it exists, a new sheet is appended.

## Requirements

- Windows with desktop Microsoft Excel. The paste script drives Excel through COM.
- [Playwright MCP](https://github.com/microsoft/playwright-mcp) registered in Claude Code:

  ```
  claude mcp add playwright --scope user -- npx @playwright/mcp@latest
  ```

### Optional: maximized browser

The skill expects a 1920×889 content area by default. To make Playwright open the browser maximized, save this as a config file, for example `%USERPROFILE%\.claude\playwright-mcp.json`:

```json
{"browser":{"launchOptions":{"args":["--start-maximized"]},"contextOptions":{"viewport":null}}}
```

Then pass it when you register the server: `npx @playwright/mcp@latest --config <path to the file>`.

## Using with GitHub Copilot

This works in VS Code agent mode and Copilot CLI on Windows. It does not work in the Copilot cloud agent on GitHub.com, because that runs on Linux without Excel.

1. Copy this folder to `%USERPROFILE%\.copilot\skills\excel-evidence\`, or to `.github\skills\excel-evidence\` in your project.
2. Register Playwright MCP in VS Code. Run **MCP: Open User Configuration** from the Command Palette and add:

   ```json
   {
     "servers": {
       "playwright": {
         "command": "npx",
         "args": ["@playwright/mcp@latest"]
       }
     }
   }
   ```

   To use the maximized-browser config above, add `"--config", "<path>"` to `args`.
3. Use Copilot Chat in **Agent** mode. Copilot asks for approval before it runs `paste.ps1` in the terminal.

## Usage

Ask Claude Code for evidence, for example:

```
Open https://example.com, go through the order flow to the last screen, and make Excel evidence in evidence_order.xlsx
```

You can also run `scripts/paste.ps1` by itself to paste images you already have:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\paste.ps1 <xlsx> [-Sheet <name>] <folder|image>...
```

## Notes

- Login credentials are asked for at run time. They are never saved in the skill or the workbook.
- The screenshot folder is deleted after the workbook is verified. The images are embedded in the .xlsx, so the workbook does not need them.
