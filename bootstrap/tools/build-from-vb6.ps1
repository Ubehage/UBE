# Builds the UBE compiler from nothing but VB6, LLVM/Clang and this repository's sources.
#
# Steps, each written to its own folder under -Destination:
#   seed      VB6 compiles bootstrap/UBE-Bootstrap.vbp into UBE-Bootstrap.exe.
#   initial   The seed compiles the UBE-written compiler.
#   compiler  That compiler compiles itself. This is the compiler to use.
# With -Verify, the result is rebuilt twice more and the outputs are compared.
param(
    [Parameter(Mandatory=$true)][string]$Destination,
    [string]$VB6 = 'C:\Program Files (x86)\Microsoft Visual Studio\VB98\VB6.EXE',
    [string]$Clang = 'C:\Program Files\LLVM\bin\clang.exe',
    [switch]$Verify
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
$target = [IO.Path]::GetFullPath($Destination)

# Stops with a message the user can act on when a prerequisite is missing.
function Require-File([string]$Path, [string]$What) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { throw "$What was not found: $Path" }
}

# Runs one PowerShell build script and stops if it reports failure.
function Invoke-Step([string]$Name, [string]$Script, [string[]]$Arguments) {
    Write-Output "STEP: $Name"
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Script @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Name failed with exit code $LASTEXITCODE" }
}

Require-File $VB6 'The VB6 compiler'
Require-File $Clang 'The Clang compiler'
if (Test-Path -LiteralPath $target) { throw "Destination already exists: $target" }
$seedDirectory = Join-Path $target 'seed'
$null = New-Item -ItemType Directory -Path $seedDirectory

# VB6 reports build errors only through the /out log, so the log is always shown.
Write-Output 'STEP: build the seed with VB6'
$project = Join-Path $root 'bootstrap\UBE-Bootstrap.vbp'
$log = Join-Path $seedDirectory 'vb6-build.log'
$arguments = '/make "' + $project + '" /out "' + $log + '" /outdir "' + $seedDirectory + '"'
# VB6 sometimes opens a harmless message box at start-up and waits. The watcher closes
# that box; it ends by itself when this script ends.
$watcher = Join-Path $PSScriptRoot 'dismiss-vb6-message.ps1'
$null = Start-Process -FilePath 'powershell.exe' -WindowStyle Hidden -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -File "' + $watcher + '" -ParentId ' + $PID)
$process = Start-Process -FilePath $VB6 -ArgumentList $arguments -Wait -PassThru
if (Test-Path -LiteralPath $log) { Get-Content -LiteralPath $log }
$seed = Join-Path $seedDirectory 'UBE-Bootstrap.exe'
if ($process.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $seed)) {
    throw "VB6 could not build the seed (exit code $($process.ExitCode)). See $log"
}

$buildCompiler = Join-Path $PSScriptRoot 'build-compiler.ps1'
$initial = Join-Path $target 'initial'
$compiler = Join-Path $target 'compiler'
Invoke-Step 'build the compiler with the seed' $buildCompiler @('-CompilerExe', $seed, '-Destination', $initial, '-Clang', $Clang)
Invoke-Step 'build the compiler with itself' $buildCompiler @('-CompilerExe', (Join-Path $initial 'UBE.exe'), '-Destination', $compiler, '-Clang', $Clang)

if ($Verify) {
    $rebuildCheck = Join-Path $root 'bootstrap\tests\self-hosting\rebuild-check.ps1'
    Invoke-Step 'verify that two further self-builds are identical' $rebuildCheck @('-InitialCompilerExe', (Join-Path $compiler 'UBE.exe'), '-Clang', $Clang)
}

Write-Output "SEED:     $seed"
Write-Output "COMPILER: $(Join-Path $compiler 'UBE.exe')"
