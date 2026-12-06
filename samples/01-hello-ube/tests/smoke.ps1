# Smoke test for the Hello, UBE! sample: builds the project with a UBE
# compiler, runs the program and checks its complete output and exit code.
# Each child process is stopped and reported if it runs past its time limit.
param(
    [string]$CompilerPath,
    [int]$TimeoutSeconds = 120
)

$ErrorActionPreference = 'Stop'

$sampleRoot = Split-Path -Parent $PSScriptRoot
$repositoryRoot = (Resolve-Path (Join-Path $sampleRoot '../..')).Path
$projectPath = Join-Path $sampleRoot 'HelloUBE.UBE'

# Runs a program with its arguments, waits at most $TimeoutSeconds, and
# returns its exit code and standard output; a program that runs too long is
# killed and reported as a failure.
function Invoke-WithTimeout([string]$FilePath, [string[]]$Arguments, [string]$Name) {
    $startInfo = New-Object System.Diagnostics.ProcessStartInfo
    $startInfo.FileName = $FilePath
    $startInfo.Arguments = (($Arguments | ForEach-Object { '"' + $_ + '"' }) -join ' ')
    $startInfo.UseShellExecute = $false
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    $process = [System.Diagnostics.Process]::Start($startInfo)
    # Read both streams asynchronously so a full pipe cannot block the child.
    $outputTask = $process.StandardOutput.ReadToEndAsync()
    $errorTask = $process.StandardError.ReadToEndAsync()
    if (-not $process.WaitForExit($TimeoutSeconds * 1000)) {
        $process.Kill()
        throw "$Name did not finish within $TimeoutSeconds seconds and was stopped."
    }
    $process.WaitForExit()
    [pscustomobject]@{ ExitCode = $process.ExitCode; Output = $outputTask.Result; Error = $errorTask.Result }
}

# The compiler the bootstrap chain leaves behind (project-docs/Target-Design.md 5.2).
if (-not $CompilerPath) {
    $CompilerPath = Join-Path $repositoryRoot 'bootstrap/bin/UBE.exe'
}

if (-not (Test-Path -LiteralPath $CompilerPath -PathType Leaf)) {
    throw "No UBE compiler at $CompilerPath. Build it with the bootstrap (bootstrap/README.md) or pass -CompilerPath."
}

# A folder name with a space and a non-ASCII letter checks that such paths work.
$temporaryRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('UBE hello pr' + [char]0x00F8 + 'vetest ' + [System.Guid]::NewGuid().ToString('N'))
$executablePath = Join-Path $temporaryRoot 'HelloUBE.exe'

try {
    New-Item -ItemType Directory -Path $temporaryRoot -ErrorAction Stop | Out-Null

    $build = Invoke-WithTimeout $CompilerPath @($projectPath, '/out', $executablePath) 'The UBE compiler'
    if ($build.ExitCode -ne 0) {
        throw "UBE compilation failed with exit code $($build.ExitCode).`n$($build.Output)$($build.Error)"
    }
    if (-not (Test-Path -LiteralPath $executablePath -PathType Leaf)) {
        throw 'UBE compilation reported success without producing the executable.'
    }

    $run = Invoke-WithTimeout $executablePath @() 'HelloUBE'
    if ($run.ExitCode -ne 0) {
        throw "HelloUBE exited with code $($run.ExitCode)."
    }

    $actual = ($run.Output -replace "`r`n", "`n")
    $expected = "Hello, UBE!`nWelcome to native Basic programming.`n2 + 3 equals:`n5`n"
    if ($actual -cne $expected) {
        throw "HelloUBE output did not match the expected text.`nExpected:`n$expected`nActual:`n$actual"
    }

    Write-Output 'Hello, UBE! smoke test passed.'
}
finally {
    if (Test-Path -LiteralPath $temporaryRoot) {
        Remove-Item -LiteralPath $temporaryRoot -Recurse -Force
    }
}
