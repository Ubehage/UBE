# The cases of the probe directives (cases.txt) and the module text of each, shared by
# record.ps1 (VB6) and the gate compiler\tests\scanner-and-if (UBE).

# The cases: Name, Constants (CondComp), Before (module lines before Main), Body (lines in
# Main), each with real line ends.
function Get-DirectiveCases {
    foreach ($line in [IO.File]::ReadAllLines((Join-Path $PSScriptRoot 'cases.txt'))) {
        if (-not $line.Trim()) { continue }
        $parts = @($line.Split('|') | ForEach-Object { $_.Trim() })
        [pscustomobject]@{ Name = $parts[0]; Constants = $parts[1]; Before = $parts[2].Replace('\n', "`r`n"); Body = $parts[3].Replace('\n', "`r`n") }
    }
}

# The module of a case: Main sets R by its lines and writes R to out.txt.
function New-DirectiveCaseSource($Case) {
    return "Attribute VB_Name = `"CaseMain`"`r`nOption Explicit`r`n$($Case.Before)`r`n`r`nSub Main()`r`nDim R As String`r`n$($Case.Body)`r`n" +
        "Dim F As Integer`r`nF = FreeFile`r`nOpen App.Path & `"\out.txt`" For Output As #F`r`nPrint #F, R`r`nClose #F`r`nEnd Sub`r`n"
}
