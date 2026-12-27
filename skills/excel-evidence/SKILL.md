---
name: excel-evidence
description: Capture browser screenshots of each screen in a web flow and paste them into an Excel evidence workbook (images only, stacked top to bottom). Works for any web system. Use when the user asks for Excel evidence / エビデンス / 证据 / 截图做成excel / 画面ショットをExcelに, or to append screenshots to an evidence .xlsx.
---

# Excel evidence

Two steps: capture full-length screenshots of every screen with Playwright MCP, then paste them into the workbook with `scripts/paste.ps1`.

**Requirements:** Windows with desktop Excel installed (the script drives Excel via COM), plus the Playwright MCP server. If either is missing, say so; don't fall back to another way of building the workbook.

**System-specific notes:** before driving a known system, read its reference file. Each one has the page structure, link selectors and a working flow script.

| System | URL | Reference |
|---|---|---|
| (none yet) | | |

For a system not listed, work it out from snapshots. Once the flow works, offer to add a reference file for it. Save it as `references/<system>.md` and add a row to the table above. Use these sections:

- **Page structure:** frames, the main content area, and how it scrolls.
- **Links:** selectors for menu items and list rows, and any traps you hit.
- **Flow:** the verified `browser_run_code_unsafe` script, with the date it was verified and its parameters.

## Workbook format (fixed by the user)

- The user names the .xlsx file. Missing → create it. Exists → append a new sheet. Never overwrite or delete existing sheets unless asked.
- Sheet contains images only: no titles, captions or descriptions.
- Images in screen order, top to bottom, at original size. First image starts at row 2, exactly one blank row between images.
- Sheet name: what the user gives, otherwise the script numbers them `1`, `2`, …

If the user gives no file name, use `evidence_<flow name>.xlsx`. Put it in the project's `evidence\` folder (next to the screenshot folders) and say where it went.

## 1. Capture screenshots

Save to a fresh folder per run, `evidence\screens_<yyyyMMdd_HHmm>\`, named `01_<screen>.png`, `02_<screen>.png`, … so name order = screen order.

Default viewport: 1920×889 (this machine's maximized browser content area). Use it as `base` below unless the user wants another size.

Plan the flow first with `browser_snapshot`. Then run the whole navigation and every capture in one `browser_run_code_unsafe` call, returning a short log (page titles, counts, item clicked) to check the flow went where expected.

### Login

If the system needs a login, use the `web-login` skill. It logs in as a named user in a named environment (DEV / IT / ST) without you seeing the credentials. Never ask for credentials, and never write them into the skill, a reference file, a script file or the workbook.

- Do the login first with web-login. Then run the flow script from the logged-in page; the script must not navigate back to the login URL.
- Ask whether the login screen should be part of the evidence. If it should, web-login captures it after typing and before submitting: save it as `01_login.png` in this run's screenshot folder and number the later screens from `02`. The username is visible in it.
- With no file name given, put the environment in the default name: `evidence_<flow name>_<ENV>.xlsx`.
- If the system has no web-login reference file yet, set one up with the user first (see web-login).

### Full-length capture: pick by how the page scrolls

Each screenshot must show the whole screen, not just the visible part. Check how the page scrolls (snapshot plus a quick `evaluate`) and use the matching method.

**A. The whole page scrolls (normal page):**

```js
await page.screenshot({ path: `${dir}/01_xxx.png`, fullPage: true });
```

**B. Content scrolls inside a frame/iframe** (fullPage leaves it cut off): stretch the viewport to the frame's content height, screenshot, shrink back.

```js
const fullFrame = async (name, file) => {          // name = the scrolling frame's name
  await page.setViewportSize(base);
  await page.waitForTimeout(500);
  const fr = page.frame({ name });
  await fr.waitForLoadState();
  const h = await fr.evaluate(() => document.scrollingElement.scrollHeight);
  const top = await page.evaluate(n => [...document.querySelectorAll('iframe,frame')]
    .find(x => x.name === n).getBoundingClientRect().top, name);
  await page.setViewportSize({ width: base.width, height: Math.max(base.height, Math.ceil(top + h) + 20) });
  await page.waitForTimeout(700);
  await page.screenshot({ path: `${dir}/${file}.png` });
  await page.setViewportSize(base);
};
```

Reset to `base` before measuring each screen: `scrollHeight` never reports less than the current viewport height.

**C. Content scrolls inside a container on the page** (fixed header/sidebar, the main area has its own scrollbar; fullPage leaves it cut off): unlock the scroll containers for the shot, then restore them.

```js
const fullContainers = async (file) => {
  const n = await page.evaluate(() => {
    const els = [...document.querySelectorAll('*')].filter(el => {
      const cs = getComputedStyle(el);
      return /(auto|scroll)/.test(cs.overflowY) && el.scrollHeight > el.clientHeight + 1;
    });
    for (const el of [document.documentElement, document.body, ...els]) {
      el.dataset.evStyle = el.getAttribute('style') ?? '';
      el.style.setProperty('overflow', 'visible', 'important');
      el.style.setProperty('height', 'auto', 'important');
      el.style.setProperty('max-height', 'none', 'important');
    }
    return els.length;
  });
  await page.waitForTimeout(500);
  await page.screenshot({ path: `${dir}/${file}.png`, fullPage: true });
  await page.evaluate(() => document.querySelectorAll('[data-ev-style]').forEach(el => {
    el.setAttribute('style', el.dataset.evStyle); delete el.dataset.evStyle;
  }));
  return n;
};
```

This is best effort: layouts built on fixed heights (e.g. `100vh` grids, virtualized lists that only render the visible rows) can still come out wrong. If one does, tell the user and capture the screen in viewport-sized parts, scrolling the container between shots.

### Locating elements

- Use `browser_snapshot` to see the page, then use role/name or `href` locators in the script.
- In table-layout pages, don't find a link via its row's heading text. A second link under the same heading often sits in its own row with no heading text, so the locator times out. Target the link by what it does (its `href` or `onclick`), or by its exact role and name.
- To open "the first item" of a result list, select the first link of the list's pattern rather than its title, so the flow still works when the data changes.

### Check the captures

Read one or two of the PNGs (always the longest one) before building the workbook. Confirm the bottom of the screen is there (last row, buttons) and nothing is cut off or overlapping.

## 2. Paste into Excel

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<this skill dir>\scripts\paste.ps1" <xlsx> [-Sheet <name>] <folder|image>...
```

A folder argument pastes its png/jpg files sorted by name. The script places each image, asks Excel which row the image ends on, and starts the next image two rows below. Don't replace this with a pre-computed layout (exceljs/openpyxl): Excel's real row height depends on font and display scaling (on this machine 15pt rows show as 12pt at 125% DPI), so computed row counts made the images overlap.

## 3. Verify

Read the positions back through Excel and report them:

```powershell
$xl = New-Object -ComObject Excel.Application; $wb = $xl.Workbooks.Open($f, 0, $true)
foreach ($w in $wb.Worksheets) { $w.Name; foreach ($s in $w.Shapes) { "{0}-{1}" -f $s.TopLeftCell.Row, $s.BottomRightCell.Row } }
$wb.Close($false); $xl.Quit()
```

Expected: first image starts at row 2, and each image starts two rows after the previous one ends. Tell the user the file path, the sheet name, each screen with its row range, and anything not captured (e.g. only page 1 of a paged list).

## 4. Clean up screenshots

paste.ps1 embeds the images in the workbook (`LinkToFile=0, SaveWithDocument=-1`), so the PNGs are not needed afterwards. Once the verification above passes, delete this run's `screens_<yyyyMMdd_HHmm>\` folder. Also delete folders left by failed or aborted attempts in this run. Tell the user the folder was removed.

Keep the folder if verification failed or the user asked to keep the screenshots. Never delete screenshot folders you did not create in this run without asking.
