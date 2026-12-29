#requires -Version 7.0
# Runs every check at once and reports all failures. Needs no Studio.
# The pacing simulation runs only with -Simulate, when the user asks for it.
param([switch]$Simulate)
$ErrorActionPreference = 'Stop'
Push-Location (Split-Path -Parent $PSScriptRoot)
$temp = Join-Path ([IO.Path]::GetTempPath()) "GoingDown-$([guid]::NewGuid())"
try {
    # Luau type definitions, matching the luau-lsp version in rokit.toml.
    $types = '.cache/roblox.d.luau'
    $hash = 'CBC2C2694857635F518D4E187E4345D5832C65A9A4BFC9E91C8D67B28E556984'
    if (!(Test-Path $types)) {
        [void](New-Item -ItemType Directory -Force .cache)
        Invoke-WebRequest 'https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/1.71.0/scripts/globalTypes.None.d.luau' -OutFile $types
    }
    if ((Get-FileHash $types).Hash -ne $hash) { throw "Unexpected contents in $types" }

    $tests = @(Get-ChildItem tests -Recurse -File -Filter '*.test.luau' |
        Where-Object { $Simulate -or $_.Name -ne 'pacing.test.luau' })
    if (!$tests.Count) { throw 'No tests found' }
    [void](New-Item -ItemType Directory $temp)

    # A check is a list of commands that must run in order.
    $checks = @(
        @{ name = 'test studio-window.test.ps1'; steps = @(, @('pwsh', '-NoProfile', '-File', 'tests/studio-window.test.ps1')) }
        @{ name = 'format'; steps = @(, @('stylua', '--check', 'src', 'tests')) }
        @{ name = 'lint'; steps = @(, @('selene', 'src', 'tests')) }
        @{ name = 'types'; steps = @(
                @('rojo', 'sourcemap', 'default.project.json', '-o', "$temp/map.json"),
                @('luau-lsp', 'analyze', "--definitions=@roblox=$types", "--sourcemap=$temp/map.json", 'src', 'tests')) }
        @{ name = 'build'; steps = @(, @('rojo', 'build', 'default.project.json', '-o', "$temp/build.rbxl")) }
    ) + @($tests | ForEach-Object { @{ name = "test $($_.Name)"; steps = @(, @('luau', $_.FullName)) } })

    $root = (Get-Location).Path
    $results = $checks | ForEach-Object -ThrottleLimit 4 -Parallel {
        $PSNativeCommandUseErrorActionPreference = $false
        Set-Location -LiteralPath $using:root
        $output = @(); $passed = $true
        foreach ($step in $_.steps) {
            $tool = $step[0]; $arguments = @($step | Select-Object -Skip 1)
            try { $output += & $tool @arguments 2>&1 | Out-String; $passed = $LASTEXITCODE -eq 0 }
            catch { $output += "$_"; $passed = $false }
            if (!$passed) { break }
        }
        [pscustomobject]@{ Name = $_.name; Passed = $passed; Output = $output -join "`n" }
    }
    foreach ($result in $results | Sort-Object Name) {
        Write-Host "$($result.Passed ? 'ok  ' : 'FAIL') $($result.Name)"
        if (!$result.Passed) { Write-Host $result.Output }
    }
    if (@($results).Count -ne $checks.Count) { throw 'A check did not report a result' }
    if ($results.Passed -contains $false) { exit 1 }
} finally {
    if (Test-Path $temp) { Remove-Item -Recurse $temp }
    Pop-Location
}
