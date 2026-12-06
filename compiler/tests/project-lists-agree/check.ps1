# Gate "project lists agree" (Target-Design 5.10, 9.3): bootstrap\UBE-Bootstrap.vbp and
# compiler\Compiler.UBE list the same shared compiler source files in the same order.
# Files are compared by their resolved full paths. The hosts are left out: the VB6 host
# (bootstrap\host\) is listed only in the .vbp, the UBE host (compiler\host\) only in
# Compiler.UBE; so are the library's files, which the .vbp lists and Compiler.UBE gets
# with the standard library. The IDE-only keys of the .vbp are ignored.
# Gate sources: bootstrap/UBE-Bootstrap.vbp compiler/Compiler.UBE std-lib/UBECore.UBE
. (Join-Path $PSScriptRoot '..\support\gate-support.ps1')
$root = Get-UbeRoot
$vbp = Join-Path $root 'bootstrap\UBE-Bootstrap.vbp'
$ube = Join-Path $root 'compiler\Compiler.UBE'
$vbpFolder = Split-Path $vbp -Parent
$ubeFolder = Split-Path $ube -Parent
$vbHost = [IO.Path]::GetFullPath((Join-Path $root 'bootstrap\host')) + '\'
$ubeHost = [IO.Path]::GetFullPath((Join-Path $root 'compiler\host')) + '\'
$library = [IO.Path]::GetFullPath((Join-Path $root 'std-lib')) + '\'

# The .vbp's modules and classes, as full paths.
$vbpFiles = @([IO.File]::ReadAllLines($vbp) | Where-Object { $_ -match '^(Module|Class)=[^;]+;\s*(.+)$' } | ForEach-Object {
    [IO.Path]::GetFullPath((Join-Path $vbpFolder $Matches[2].Trim()))
})
# Compiler.UBE's Source lines (project-files.md: Source = "path", / or \ between folders).
$ubeLines = [IO.File]::ReadAllLines($ube)
Test-Check (($ubeLines | Where-Object { $_.Trim() -and -not $_.TrimStart().StartsWith("'") } | Select-Object -First 1) -eq 'UBE-Project 1') 'Compiler.UBE starts with UBE-Project 1'
$ubeFiles = @($ubeLines | Where-Object { $_ -match '^\s*Source\s*=\s*"(.*)"\s*$' } | ForEach-Object {
    [IO.Path]::GetFullPath((Join-Path $ubeFolder ($Matches[1].Replace('/', '\'))))
})

function Test-Shared([string]$Path) {
    return -not ($Path.StartsWith($vbHost, [StringComparison]::OrdinalIgnoreCase) -or
                 $Path.StartsWith($ubeHost, [StringComparison]::OrdinalIgnoreCase) -or
                 $Path.StartsWith($library, [StringComparison]::OrdinalIgnoreCase))
}
$vbpShared = @($vbpFiles | Where-Object { Test-Shared $_ })
$ubeShared = @($ubeFiles | Where-Object { Test-Shared $_ })
Write-Output ".vbp shared files: $($vbpShared -join ', ')"
Write-Output "Compiler.UBE shared files: $($ubeShared -join ', ')"
Test-Check ($vbpShared.Count -gt 0) 'the .vbp lists shared compiler source'
foreach ($file in $vbpShared + $ubeShared) {
    Test-Check (Test-Path -LiteralPath $file -PathType Leaf) "listed file exists: $file"
}
$same = ($vbpShared.Count -eq $ubeShared.Count)
if ($same) {
    for ($index = 0; $index -lt $vbpShared.Count; $index++) {
        if (-not [string]::Equals($vbpShared[$index], $ubeShared[$index], [StringComparison]::OrdinalIgnoreCase)) { $same = $false }
    }
}
Test-Check $same 'the .vbp and Compiler.UBE list the same shared files in the same order' ("vbp: " + ($vbpShared -join ', ') + "`nUBE: " + ($ubeShared -join ', '))

# Every VB6 host module of the .vbp is in bootstrap\host\, and no UBE host module is in the .vbp.
Test-Check (@($vbpFiles | Where-Object { $_.StartsWith($ubeHost, [StringComparison]::OrdinalIgnoreCase) }).Count -eq 0) 'the .vbp lists no module of the UBE host'
Test-Check (@($ubeFiles | Where-Object { $_.StartsWith($vbHost, [StringComparison]::OrdinalIgnoreCase) }).Count -eq 0) 'Compiler.UBE lists no module of the VB6 host'

# The standard library's project file, which the root search looks for (5.9).
$coreLines = [IO.File]::ReadAllLines((Join-Path $root 'std-lib\UBECore.UBE'))
Test-Check (($coreLines | Where-Object { $_.Trim() -and -not $_.TrimStart().StartsWith("'") } | Select-Object -First 1) -eq 'UBE-Project 1') 'std-lib\UBECore.UBE starts with UBE-Project 1'
Test-Check (@($coreLines | Where-Object { $_ -match '^\s*Name\s*=\s*"UBECore"\s*$' }).Count -eq 1) 'std-lib\UBECore.UBE is named UBECore'
Test-Check (@($coreLines | Where-Object { $_ -match '^\s*Kind\s*=\s*"Library"\s*$' }).Count -eq 1) 'std-lib\UBECore.UBE is a Library'
Complete-Gate
