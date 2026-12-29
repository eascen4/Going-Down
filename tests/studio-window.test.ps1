#requires -Version 7.0
# Run in a fresh pwsh. Both workers see only fake windows, and the native call is a stub.
$ErrorActionPreference = 'Stop'
Add-Type -TypeDefinition @"
using System;
using System.Threading;
namespace Studio {
    public static class Native {
        public static string[] Titles = { "", "First", "Second" };
        public static Barrier Ready = new Barrier(2);
        public static Barrier Writing = new Barrier(2);
        public static bool SetWindowText(int id, string title) {
            // Without a lock both claims pass the check before either title changes.
            Writing.SignalAndWait(1000);
            Titles[id] = title;
            return true;
        }
    }
}
"@
$scriptPath = Join-Path $PSScriptRoot '../scripts/studio-window.ps1'
$workers = foreach ($id in 1,2) {
    Start-ThreadJob -ArgumentList $id,$scriptPath -ScriptBlock {
        param($id,$scriptPath)
        function Get-Process {
            foreach ($number in 1,2) {
                [pscustomobject]@{ Id = $number; MainWindowHandle = $number; MainWindowTitle = [Studio.Native]::Titles[$number] }
            }
        }
        function Add-Type {}
        if (![Studio.Native]::Ready.SignalAndWait(10000)) { throw 'Worker timeout' }
        try {
            & $scriptPath name -Window $id -Studio "test$id" -Title "Test $id" -Room
        } catch {
            if ($_.Exception.Message -notlike 'Another window is already changing the room:*') { throw }
            'refused'
        }
    }
}
try {
    $results = @($workers | Receive-Job -Wait)
    if (($results -eq 'refused').Count -ne 1 -or ([Studio.Native]::Titles -like '* (ROOM) *').Count -ne 1) {
        throw "Expected one room claim and one refusal. Got $results"
    }
    'ok   competing room claims'
} finally {
    $workers | Remove-Job -Force
}
