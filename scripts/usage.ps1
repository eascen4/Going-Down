# Prints how much of the Claude and Astra (Codex) plans is used: the 5-hour window and the week.
# Claude is asked live and it costs no tokens. Codex only notes its usage in its logs while it works,
# so that reading has an age. Exits with 1 if either can't be read.
$failed = $false

# claude -p "/usage" isn't in Claude's docs, so an update may break it.
$reply = try { $null | claude -p '/usage' --no-session-persistence 2>&1 | Out-String } catch { "$_" }
$lines = @($reply -split '\r?\n' | Where-Object { $_ -match '^Current (session|week).*% used' })
if (($lines -match '^Current session') -and ($lines -match '^Current week')) {
    'Claude'
    $lines | ForEach-Object { '  ' + ($_ -replace '^Current session', '5-hour window' -replace '^Current week', 'Week') }
} else {
    $failed = $true
    "Claude: couldn't read the usage. It answered:"
    $reply.Trim()
}

$codexHome = $env:CODEX_HOME ? $env:CODEX_HOME : (Join-Path $HOME '.codex')
$logs = Get-ChildItem (Join-Path $codexHome 'sessions') -Recurse -Filter *.jsonl -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending | Select-Object -First 10
# Some entries have empty windows, so take the newest one that has numbers.
$newest = $logs | ForEach-Object {
    Select-String -LiteralPath $_.FullName -Pattern '"rate_limits":\{.*"used_percent"' | Select-Object -Last 1
} | ForEach-Object {
    $entry = try { $_.Line | ConvertFrom-Json } catch { $null }
    if ($entry.payload.rate_limits.primary) { $entry }
} | Sort-Object { ([datetime]$_.timestamp).ToUniversalTime() } | Select-Object -Last 1

if ($newest) {
    $now = [DateTimeOffset]::UtcNow
    $age = [int]($now.UtcDateTime - ([datetime]$newest.timestamp).ToUniversalTime()).TotalMinutes
    "Astra (read $age minutes ago; use on another device since then doesn't show)"
    foreach ($window in $newest.payload.rate_limits.primary, $newest.payload.rate_limits.secondary) {
        if (-not $window) { continue }
        $name = switch ($window.window_minutes) { 300 { '5-hour window' } 10080 { 'Week' } default { "$_ minutes" } }
        $resets = [DateTimeOffset]::FromUnixTimeSeconds($window.resets_at)
        if ($resets -le $now) { "  ${name}: has reset since that reading" }
        else { "  ${name}: $($window.used_percent)% used, resets $($resets.LocalDateTime.ToString('MMM d, h:mm tt'))" }
    }
} else {
    $failed = $true
    "Astra: no usage found in the Codex logs."
}
exit [int]$failed
