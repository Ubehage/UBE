# Runs every test gate in the repository once and records which pass.
#
# A gate is a check script under bootstrap/tests, compiler/tests, runtime/tests or
# std-lib/tests. Each gate runs in its own process with the supplied compiler and
# seed. Results go to results.tsv in -Output, with one log per gate beside it.
# The script exits 0 only when no gate failed or timed out.
#
# -Since <git revision> runs only the gates that the files changed since that revision can
# affect (the working tree compared with the revision, and files git does not know yet).
# A gate that runs always runs whole. The other gates are listed as UNAFFECTED. Without
# -Since every gate runs. -List runs nothing and lists the gates that would run as LISTED.
param(
    [Parameter(Mandatory=$true)][string]$CompilerExe,
    [Parameter(Mandatory=$true)][string]$BootstrapExe,
    [Parameter(Mandatory=$true)][string]$Output,
    [string]$Filter = '',
    [string]$Since = '',
    [switch]$List,
    [int]$TimeoutSeconds = 1500
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
$CompilerExe = [IO.Path]::GetFullPath($CompilerExe)
$BootstrapExe = [IO.Path]::GetFullPath($BootstrapExe)
foreach ($path in $CompilerExe, $BootstrapExe) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Executable was not found: $path" }
}
$Output = [IO.Path]::GetFullPath($Output)
if (Test-Path -LiteralPath $Output) { throw "Output folder already exists: $Output" }
$null = New-Item -ItemType Directory -Path $Output
$results = Join-Path $Output 'results.tsv'

# Appends one result line; tabs inside a field would break the table.
function Add-Result([string]$Status, [string]$Exit, [string]$Seconds, [string]$Script, [string]$Note) {
    $line = @($Status, $Exit, $Seconds, $Script, ($Note -replace "[`t`r`n]+", ' ')) -join "`t"
    Add-Content -LiteralPath $results -Value $line -Encoding UTF8
}
Set-Content -LiteralPath $results -Value "status`texit`tseconds`tscript`tnote" -Encoding UTF8

# Scripts in the test folders that are helpers, oracles, benchmarks, or reproductions
# of earlier behavior. They are not gates and are listed as skipped.
# callnew/fault-check.ps1 is run by callnew/check.ps1.
$notGates = 'fault-tail|oracle|probe-|performance[\\/]check|floating-vectors|NativeMemory|rebuild-check|callnew[\\/]fault-check'
# Gates whose file name does not contain "check".
$alsoGates = 'arithmetic.ps1', 'formatting.ps1', 'power.ps1', 'integer-conversions.ps1', 'construct-diagnostics.ps1', 'counted-boundaries.ps1'
# Parameters this script can supply to a gate.
$supplied = @{ CompilerExe = $CompilerExe; BootstrapExe = $BootstrapExe; SeedExe = $BootstrapExe }

$scripts = foreach ($folder in 'bootstrap\tests', 'compiler\tests', 'runtime\tests', 'std-lib\tests') {
    Get-ChildItem -LiteralPath (Join-Path $root $folder) -Recurse -Filter *.ps1
}
# Many gates start VB6, which sometimes opens a harmless message box and waits. The
# watcher closes that box; it ends by itself when this script ends.
$watcher = Join-Path $PSScriptRoot 'dismiss-vb6-message.ps1'
$null = Start-Process -FilePath 'powershell.exe' -WindowStyle Hidden -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -File "' + $watcher + '" -ParentId ' + $PID)

# What a gate depends on. The first pattern that matches the gate's path decides.
#   product: the gate builds or runs programs with the compiler, so every source of the
#            compiler, the library, the runtime and the seed can change its result.
#   modules: the gate tests the source modules its script names, built into a test program.
#            Only those modules can change its result, and the seed when the seed builds
#            the test program. When the compiler builds the test program, a wrong build
#            is left to the product gates and to the self-build comparison to find.
$scopes = @(
    @{ Pattern = '^bootstrap\\tests\\(constant-text|integer-operations|self-hosting|concurrent-compilation)\\'; Scope = 'product' },
    @{ Pattern = '^bootstrap\\tests\\'; Scope = 'modules' },
    @{ Pattern = '^runtime\\tests\\(callnew|resource-concurrency)\\'; Scope = 'modules' },
    @{ Pattern = '^runtime\\tests\\managed-text\\(managed-roles|support-roles|collector)-check'; Scope = 'modules' },
    @{ Pattern = '^runtime\\tests\\floating-point\\(integer-conversion|text-formatting)-check'; Scope = 'modules' },
    @{ Pattern = '^std-lib\\tests\\'; Scope = 'modules' },
    @{ Pattern = '^compiler\\tests\\class-members\\binding-check'; Scope = 'modules' },
    @{ Pattern = '^compiler\\tests\\conditional-compilation\\(expression|selection|scanner)-check'; Scope = 'modules' },
    @{ Pattern = '^compiler\\tests\\ide-context\\(binding|loading)-check'; Scope = 'modules' },
    @{ Pattern = '^compiler\\tests\\scanner-cancellation\\'; Scope = 'modules' }
)
$productSources = 'compiler/src/', 'compiler/llvm/', 'compiler/Compiler.UBE', 'std-lib/', 'runtime/', 'bootstrap/src/', 'bootstrap/UBE-Bootstrap.vbp'
$seedSources = 'bootstrap/src/', 'runtime/bootstrap/', 'bootstrap/UBE-Bootstrap.vbp'
# Words in a gate's script that show it uses a whole part of the project.
$markers = @(
    @{ Pattern = 'self-host-sources|Compiler\.UBE'; Sources = $productSources },
    @{ Pattern = 'UBECore|package-library'; Sources = @('std-lib/') },
    @{ Pattern = 'managed-support|build-runtime|windows-runtime'; Sources = @('runtime/', 'std-lib/src/win-lib/runtime/', 'compiler/llvm/') },
    @{ Pattern = 'llvm-templates|templates\.(json|bin)'; Sources = @('compiler/llvm/') },
    @{ Pattern = 'BootstrapExe|SeedExe|VB6'; Sources = $seedSources }
)
# The source modules by name, to find the ones a script names.
$moduleFiles = New-Object 'System.Collections.Generic.Dictionary[string,string]'
foreach ($folder in 'compiler\src', 'std-lib\src') {
    foreach ($file in Get-ChildItem -LiteralPath (Join-Path $root $folder) -Recurse -File -Include *.bas, *.cls) {
        $moduleFiles[$file.BaseName] = $file.FullName.Substring($root.Length).TrimStart('\', '/').Replace('\', '/')
    }
}

# The files and folders (ending in /) whose change can change the result of a gate.
function Get-GateSources([IO.FileInfo]$Script, [string]$Relative) {
    $sources = New-Object 'System.Collections.Generic.List[string]'
    $folder = $Script.DirectoryName
    $sources.Add($folder.Substring($root.Length).TrimStart('\', '/').Replace('\', '/') + '/')
    $sources.Add('bootstrap/tools/')
    $scope = 'product'
    foreach ($entry in $scopes) { if ($Relative -match $entry.Pattern) { $scope = $entry.Scope; break } }
    # The script, and the scripts beside it that it names.
    $text = [IO.File]::ReadAllText($Script.FullName)
    foreach ($other in Get-ChildItem -LiteralPath $folder -Filter *.ps1) {
        if ($other.FullName -ne $Script.FullName -and $text.Contains($other.Name)) { $text += "`n" + [IO.File]::ReadAllText($other.FullName) }
    }
    # Test folders the script takes files from.
    foreach ($match in [regex]::Matches($text, '\.\.[\\/]([A-Za-z0-9-]+)[\\/]')) {
        $sibling = Join-Path (Split-Path $folder -Parent) $match.Groups[1].Value
        if (Test-Path -LiteralPath $sibling -PathType Container) { $sources.Add($sibling.Substring($root.Length).TrimStart('\', '/').Replace('\', '/') + '/') }
    }
    foreach ($match in [regex]::Matches($text, '(bootstrap|compiler|runtime|std-lib)[\\/]tests[\\/]([A-Za-z0-9-]+)')) {
        $sources.Add($match.Groups[1].Value + '/tests/' + $match.Groups[2].Value + '/')
    }
    if ($text -match 'NativeMemory') { $sources.Add('bootstrap/tests/NativeMemory.ps1') }
    if ($scope -eq 'product') { $sources.AddRange([string[]]$productSources); return $sources.ToArray() }
    foreach ($marker in $markers) { if ($text -match $marker.Pattern) { $sources.AddRange([string[]]$marker.Sources) } }
    foreach ($match in [regex]::Matches($text, '[A-Za-z_][A-Za-z0-9_]*')) {
        if ($moduleFiles.ContainsKey($match.Value)) { $sources.Add($moduleFiles[$match.Value]) }
    }
    return $sources.ToArray()
}

# The files changed since the revision, with forward slashes.
$changed = $null
if ($Since) {
    $changed = @(& git -C $root diff --name-only $Since --)
    if ($LASTEXITCODE -ne 0) { throw "git could not compare the working tree with: $Since" }
    $changed += @(& git -C $root ls-files --others --exclude-standard)
    if ($LASTEXITCODE -ne 0) { throw 'git could not list the files it does not know.' }
    $changed = @($changed | Where-Object { $_ } | ForEach-Object { $_.Replace('\', '/') })
    Write-Output "Changed files since ${Since}: $($changed.Count)"
}

# Tells whether one of the changed files is one of the sources.
function Test-Affected([string[]]$Sources) {
    foreach ($path in $changed) {
        foreach ($source in $Sources) {
            if ($source.EndsWith('/')) {
                if ($path.StartsWith($source, [StringComparison]::OrdinalIgnoreCase)) { return $true }
            } elseif ([string]::Equals($path, $source, [StringComparison]::OrdinalIgnoreCase)) { return $true }
        }
    }
    return $false
}

$failed = 0
$number = 0
foreach ($script in ($scripts | Sort-Object FullName)) {
    $relative = $script.FullName.Substring($root.Length).TrimStart('\', '/')
    if ($Filter -and $relative -notmatch $Filter) { continue }
    $isGate = ($script.Name -like '*check*') -or ($alsoGates -contains $script.Name)
    if (-not $isGate -or $relative -match $notGates) {
        Add-Result 'SKIP' '' '' $relative 'not a gate: helper, oracle, benchmark or reproduction of earlier behavior'
        continue
    }
    if ($null -ne $changed -and -not (Test-Affected (Get-GateSources $script $relative))) {
        Add-Result 'UNAFFECTED' '' '' $relative "no file changed since $Since can change its result"
        continue
    }
    $parameters = $null
    try { $parameters = (Get-Command -Name $script.FullName).Parameters } catch { $parameters = $null }
    if ($null -eq $parameters) {
        Add-Result 'SKIP' '' '' $relative 'its parameters could not be read'
        continue
    }
    $arguments = @()
    $missing = @()
    foreach ($name in $parameters.Keys) {
        $mandatory = $false
        foreach ($attribute in $parameters[$name].Attributes) {
            if ($attribute -is [System.Management.Automation.ParameterAttribute] -and $attribute.Mandatory) { $mandatory = $true }
        }
        if ($supplied.ContainsKey($name)) { $arguments += @("-$name", ('"' + $supplied[$name] + '"')) }
        elseif ($mandatory) { $missing += $name }
    }
    if ($missing.Count -gt 0) {
        Add-Result 'SKIP' '' '' $relative "needs input produced by another gate: $($missing -join ', ')"
        continue
    }
    if ($List) {
        Add-Result 'LISTED' '' '' $relative ''
        continue
    }
    $number++
    $log =Join-Path $Output ('{0:000}-{1}.log' -f $number, ($relative -replace '[\\/]', '_'))
    $errorLog = $log + '.err'
    $argumentText = '-NoProfile -ExecutionPolicy Bypass -File "' + $script.FullName + '" ' + ($arguments -join ' ')
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $process = Start-Process -FilePath 'powershell.exe' -ArgumentList $argumentText -WorkingDirectory $root -NoNewWindow -PassThru -RedirectStandardOutput $log -RedirectStandardError $errorLog
    # Reading the handle now keeps the exit code available after the process ends.
    $null = $process.Handle
    $status = 'PASS'
    $exit = ''
    if (-not $process.WaitForExit($TimeoutSeconds * 1000)) {
        try { & taskkill.exe /PID $process.Id /T /F | Out-Null } catch { }
        $status = 'TIMEOUT'
    } else {
        $process.WaitForExit()
        $exit = [string]$process.ExitCode
        if ($process.ExitCode -ne 0) { $status = 'FAIL' }
    }
    $note = ''
    if ($status -ne 'PASS') {
        $failed++
        $tail = @()
        if (Test-Path -LiteralPath $errorLog) { $tail += @(Get-Content -LiteralPath $errorLog -TotalCount 2) }
        if (Test-Path -LiteralPath $log) { $tail += @(Get-Content -LiteralPath $log -Tail 1) }
        $note = ($tail -join ' | ')
        if ($note.Length -gt 300) { $note = $note.Substring(0, 300) }
    }
    Add-Result $status $exit ([string][int]$timer.Elapsed.TotalSeconds) $relative $note
    Write-Output "$status $relative"
}
Write-Output "Results: $results"
if ($failed -gt 0) { Write-Output "$failed gate(s) failed or timed out."; exit 1 }
exit 0
