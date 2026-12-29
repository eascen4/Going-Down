#requires -Version 7.0
# Gives a thread its own Studio window, named in the taskbar so the user can find it.
#   pwsh -File scripts/studio-window.ps1 list
#   pwsh -File scripts/studio-window.ps1 open
#   pwsh -File scripts/studio-window.ps1 name -Window <number from open> -Studio <studio_id> -Title 'Elevator repair' [-Room]
# -Room marks the one window whose thread may change the room. Only one can be open.
param(
    [Parameter(Mandatory)][ValidateSet('list', 'open', 'name')][string]$Action,
    [int]$Window,
    [string]$Studio,
    [string]$Title,
    [switch]$Room
)
$ErrorActionPreference = 'Stop'
$placeId, $gameId = '122839479902519', '10791586939'

function Get-Window { @(Get-Process RobloxStudioBeta -ErrorAction Ignore | Where-Object MainWindowTitle) }

# Keep the user's playtest notes before Studio deletes its old logs.
if ($Action -ne 'name') { [void](& "$PSScriptRoot/playtest-notes.ps1") }

switch ($Action) {
    'list' {
        Get-Window | ForEach-Object { "$($_.Id)  $($_.MainWindowTitle)" }
    }
    'open' {
        # The newest installed version; an older folder can remain after an update.
        $exe = Get-ChildItem "$env:LOCALAPPDATA\Roblox\Versions\*\RobloxStudioBeta.exe" |
            Sort-Object LastWriteTime | Select-Object -Last 1
        if (!$exe) { throw 'Roblox Studio is not installed' }
        $process = Start-Process $exe.FullName -PassThru -ArgumentList '-task', 'EditPlace', '-placeId', $placeId, '-universeId', $gameId
        $deadline = (Get-Date).AddSeconds(50)
        do {
            Start-Sleep -Milliseconds 500
            $process.Refresh()
            if ($process.HasExited) { throw 'Studio closed while opening. It may be updating: try again.' }
        } until ($process.MainWindowTitle -like 'Going Down*' -or (Get-Date) -gt $deadline)
        if ($process.MainWindowTitle -notlike 'Going Down*') { throw "Window $($process.Id) has not opened the place yet" }
        "Opened window $($process.Id)"
    }
    'name' {
        if (!$Window -or !$Studio -or !$Title) { throw 'name needs -Window, -Studio and -Title' }
        # A window title is the claim. Inspect and change it under one lock across worktrees.
        $mutex = [Threading.Mutex]::new($false, "Local\GoingDown-Studio-$placeId")
        $held = $false
        try {
            try { $held = $mutex.WaitOne(15000) }
            catch [Threading.AbandonedMutexException] { $held = $true }
            if (!$held) { throw 'Timed out waiting to name the Studio window' }
            $target = Get-Window | Where-Object Id -EQ $Window
            if (!$target) { throw "No Studio window $Window" }
            $other = Get-Window | Where-Object { $_.Id -ne $Window -and $_.MainWindowTitle -like '* (ROOM) *' }
            if ($Room -and $other) { throw "Another window is already changing the room: $($other.MainWindowTitle)" }
            Add-Type -Namespace Studio -Name Native -MemberDefinition '[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern bool SetWindowText(IntPtr window, string text);'
            # The studio_id lets the thread find its window again later.
            $text = "$Title$($Room ? ' (ROOM)' : '') - Going Down [$Studio]"
            if (![Studio.Native]::SetWindowText($target.MainWindowHandle, $text)) { throw 'Windows refused the new title' }
            $text
        } finally {
            if ($held) { $mutex.ReleaseMutex() }
            $mutex.Dispose()
        }
    }
}
