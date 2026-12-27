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
