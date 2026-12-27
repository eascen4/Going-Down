#requires -Version 7.0
# Lists the notes written in the playtest panel, oldest first.
#   pwsh -File scripts/playtest-notes.ps1 [-Since 2026-12-26]
# Notes start out in Studio's logs, which Studio deletes after a day or so. Each run copies new ones
# to Assets/GoingDown/playtest-notes.jsonl; studio-window.ps1 runs this too.
param([datetime]$Since = [datetime]::MinValue)
$ErrorActionPreference = 'Stop'
$kept = 'C:/Users/easce/Projects/Roblox/Assets/GoingDown/playtest-notes.jsonl'
$known = [Collections.Generic.HashSet[string]]::new([string[]]@(if (Test-Path $kept) { Get-Content $kept }))
foreach ($log in Get-ChildItem "$env:LOCALAPPDATA\Roblox\logs\*Studio*.log" | Sort-Object LastWriteTime) {
    foreach ($line in Select-String -LiteralPath $log.FullName -Pattern '\[FLog::CreatorOutput\] \[NOTE\] (\{.*\})\s*$') {
        $note = $line.Matches[0].Groups[1].Value
        if ($known.Add($note)) { Add-Content -LiteralPath $kept -Value $note }
    }
}
if (Test-Path $kept) {
    Get-Content $kept | Where-Object { ($_ | ConvertFrom-Json).when -ge $Since } | Sort-Object { ($_ | ConvertFrom-Json).when }
}
