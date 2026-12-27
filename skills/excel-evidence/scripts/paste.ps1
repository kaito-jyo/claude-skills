# Usage: powershell -File paste.ps1 <xlsx> [-Sheet <name>] <image|folder>...
# Creates <xlsx> if missing, otherwise appends a new sheet.
# Images are pasted top to bottom at original size: first at row 2, one blank row between.
# Uses Excel itself (COM) so positions follow Excel's real row heights.
param(
    [Parameter(Mandatory = $true, Position = 0)][string]$Xlsx,
    [string]$Sheet,
    [Parameter(Mandatory = $true, Position = 1, ValueFromRemainingArguments = $true)][string[]]$Inputs
)
$ErrorActionPreference = 'Stop'

$Xlsx = [IO.Path]::GetFullPath($Xlsx)
$images = foreach ($p in $Inputs) {
    $full = [IO.Path]::GetFullPath($p)
    if (Test-Path $full -PathType Container) {
        Get-ChildItem $full -File | Where-Object { $_.Extension -match '^\.(png|jpe?g)$' } | Sort-Object Name | ForEach-Object FullName
    } else { $full }
}

$xl = New-Object -ComObject Excel.Application
$xl.Visible = $false
$xl.DisplayAlerts = $false
try {
    $exists = Test-Path $Xlsx
    if ($exists) {
        $wb = $xl.Workbooks.Open($Xlsx)
        $names = @(foreach ($s in $wb.Worksheets) { $s.Name })
        $ws = $wb.Worksheets.Add([Type]::Missing, $wb.Worksheets.Item($wb.Worksheets.Count))
    } else {
        $wb = $xl.Workbooks.Add()
        while ($wb.Worksheets.Count -gt 1) { $wb.Worksheets.Item($wb.Worksheets.Count).Delete() }
        $names = @()
        $ws = $wb.Worksheets.Item(1)
    }

    if (-not $Sheet) {
        $n = 1
        while ($names -contains "$n") { $n++ }
        $Sheet = "$n"
    } elseif ($names -contains $Sheet) {
        throw "Sheet already exists: $Sheet"
    }
    $ws.Name = $Sheet

    $row = 2
    foreach ($img in $images) {
        $top = $ws.Rows($row).Top
        # -1, -1 = original size
        $pic = $ws.Shapes.AddPicture($img, 0, -1, 0, $top, -1, -1)
        $pic.ScaleHeight(1, -1)
        $pic.ScaleWidth(1, -1)
        $bottom = $pic.Top + $pic.Height
        $last = $row
        while ($ws.Rows($last).Top + $ws.Rows($last).Height -lt $bottom) { $last++ }
        $row = $last + 2
    }

    $ws.Activate()
    [void]$ws.Range('A1').Select()
    if ($exists) { $wb.Save() } else { $wb.SaveAs($Xlsx, 51) }
    $wb.Close($false)
    "{0}: {1} [sheet ""{2}"", {3} images]" -f ($(if ($exists) { 'Appended' } else { 'Created' }), $Xlsx, $Sheet, @($images).Count)
} finally {
    $xl.Quit()
    [void][Runtime.InteropServices.Marshal]::ReleaseComObject($xl)
}
