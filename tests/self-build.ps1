# Builds the 64-bit compiler three times and checks that it builds itself: the seed (ube.exe made by VB6 from
# bootstrap/UBE.vbp) compiles bootstrap/UBE64.vbp into stage 1, stage 1 compiles it into stage 2, stage 2 into
# stage 3. The three must be the same program, byte for byte apart from the link time in the header. Reports
# how long each build took; stage 2's time is the self-build time (UBE built by UBE).
#
# Usage: powershell -NoProfile -File tests/self-build.ps1 -Compiler <path to the seed's ube.exe> [-OutDir <folder>]
# With -OutDir, stage 2's ube.exe is copied there (for tests/run-tests.ps1). Exit code 0 when all went well.
param(
    [Parameter(Mandatory = $true)][string]$Compiler,
    [string]$OutDir = ''
)
$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$Project = Join-Path $Root 'bootstrap\UBE64.vbp'
$Compiler = (Resolve-Path $Compiler).Path
$Work = Join-Path ([IO.Path]::GetTempPath()) ('ube-self-' + [guid]::NewGuid().ToString('N'))

# Every stage is in a folder of its own under Work, with the repository's library one folder up.
New-Item -ItemType Directory -Path $Work | Out-Null
Copy-Item -Recurse (Join-Path $Root 'std-lib') (Join-Path $Work 'std-lib')
foreach ($name in 'seed', 'stage1', 'stage2', 'stage3') { New-Item -ItemType Directory -Path (Join-Path $Work $name) | Out-Null }
Copy-Item $Compiler (Join-Path $Work 'seed\ube.exe')

# Runs one stage's compiler on the project; returns its time in milliseconds, or -1 when it failed.
function Build($from, $to) {
    $exe = Join-Path $Work "$from\ube.exe"
    $out = Join-Path $Work "$to\ube.exe"
    $watch = [Diagnostics.Stopwatch]::StartNew()
    # The compiler's messages on standard error must not stop the script.
    $ErrorActionPreference = 'Continue'
    $messages = & $exe $Project $out 2>&1
    $code = $LASTEXITCODE
    $watch.Stop()
    if (($code -ne 0) -or -not (Test-Path $out)) {
        Write-Host "FAIL ${to}: the compiler of $from gave exit code $code"
        $messages | Select-Object -First 20 | ForEach-Object { Write-Host "  $_" }
        return -1
    }
    return $watch.ElapsedMilliseconds
}

# Tells whether two programs are the same apart from the link time (TimeDateStamp, 4 bytes at 8 after the PE
# signature, whose place is at 60).
function Same($a, $b) {
    $x = [IO.File]::ReadAllBytes((Join-Path $Work "$a\ube.exe"))
    $y = [IO.File]::ReadAllBytes((Join-Path $Work "$b\ube.exe"))
    if ($x.Length -ne $y.Length) { return $false }
    $stamp = [BitConverter]::ToInt32($x, 60) + 8
    for ($i = 0; $i -lt $x.Length; $i++) {
        if (($i -ge $stamp) -and ($i -lt ($stamp + 4))) { continue }
        if ($x[$i] -ne $y[$i]) { return $false }
    }
    return $true
}

$ok = $true
try {
    $times = @{}
    foreach ($pair in @(@('seed', 'stage1'), @('stage1', 'stage2'), @('stage2', 'stage3'))) {
        $ms = Build $pair[0] $pair[1]
        if ($ms -lt 0) { $ok = $false; break }
        $times[$pair[1]] = $ms
        Write-Output ("{0} built by {1}: {2} ms" -f $pair[1], $pair[0], $ms)
    }
    if ($ok) {
        if (-not (Same 'stage1' 'stage2')) { Write-Output 'FAIL stage 2 differs from stage 1'; $ok = $false }
        if (-not (Same 'stage2' 'stage3')) { Write-Output 'FAIL stage 3 differs from stage 2'; $ok = $false }
    }
    if ($ok) {
        Write-Output ("The compiler builds itself: stages 1 to 3 are the same program ({0} bytes). Self-build time: {1} ms." -f (Get-Item (Join-Path $Work 'stage2\ube.exe')).Length, $times['stage2'])
        if ($OutDir -ne '') {
            if (-not (Test-Path $OutDir)) { New-Item -ItemType Directory -Path $OutDir | Out-Null }
            Copy-Item (Join-Path $Work 'stage2\ube.exe') (Join-Path $OutDir 'ube.exe') -Force
        }
    }
} finally {
    Remove-Item -Recurse -Force $Work -ErrorAction SilentlyContinue
}
if ($ok) { exit 0 } else { exit 1 }
