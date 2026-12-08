<#
Drives the VB6 build machine "UBE Build W11" from the owner's PC. VB6 runs
only there (Agent-permissions.md). The machine is started hidden, used, shut
down from inside and restored to its snapshot "Prepared for builds".

  vb6-machine.ps1 -Seed
      makes bootstrap\UBE-Bootstrap.vbp and copies the seed to bootstrap\bin.
  vb6-machine.ps1 -Record name1,name2
      makes each compiler\tests\programs\<name>\<name>.vbp, runs it there and
      writes its output to that folder's expected.txt.
  -Keep leaves the machine running (for several calls in a row).
#>
param(
    [switch]$Seed,
    [string[]]$Record = @(),
    [switch]$Keep
)

$ErrorActionPreference = 'Stop'
# "powershell -File" passes a list as one word; split it.
$Record = @($Record | ForEach-Object { $_ -split ',' } | Where-Object { $_ -ne '' })
$vbox = 'C:\Program Files\Oracle\VirtualBox\VBoxManage.exe'
$vm = 'UBE Build W11'
$snapshot = 'Prepared for builds'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
$guestRoot = 'C:\Users\Ubehage\UBE'
$guestPs = 'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe'
$env:MSYS_NO_PATHCONV = '1'

function Invoke-VBox([string[]]$Arguments) {
    $ErrorActionPreference = 'Continue'
    $output = & $vbox @Arguments 2>&1
    if ($LASTEXITCODE -ne 0) { throw ("VBoxManage " + ($Arguments -join ' ') + " failed: " + ($output -join "`n")) }
    return $output
}

function Get-VmState {
    $info = & $vbox showvminfo $vm --machinereadable
    foreach ($line in $info) { if ($line -match '^VMState="(.*)"') { return $Matches[1] } }
    return 'unknown'
}

function Start-Machine {
    if ((Get-VmState) -ne 'running') { Invoke-VBox @('startvm', $vm, '--type', 'headless') | Out-Null }
    $deadline = (Get-Date).AddMinutes(5)
    while ((Get-Date) -lt $deadline) {
        $users = & $vbox guestproperty get $vm '/VirtualBox/GuestInfo/OS/LoggedInUsers' 2>$null
        if ($users -match 'Value: [1-9]') {
            # The guest refuses logons for a while after the desktop appears;
            # its error text must not stop the script.
            $previous = $ErrorActionPreference
            $ErrorActionPreference = 'Continue'
            $probe = & $vbox guestcontrol $vm run --username Ubehage --exe 'C:\Windows\System32\cmd.exe' --wait-stdout -- cmd.exe /c echo ready 2>&1
            $ErrorActionPreference = $previous
            if (($probe | ForEach-Object { "$_" }) -match 'ready') { return }
            $lastProbe = ($probe | ForEach-Object { "$_" }) -join ' '
        }
        Start-Sleep -Seconds 3
    }
    throw "The build machine did not become ready within 5 minutes. Last answer: $lastProbe"
}

function Stop-Machine {
    if ((Get-VmState) -eq 'running') {
        & $vbox guestcontrol $vm run --username Ubehage --exe 'C:\Windows\System32\shutdown.exe' -- shutdown.exe /s /t 0 2>$null | Out-Null
        $deadline = (Get-Date).AddMinutes(3)
        while ((Get-VmState) -ne 'poweroff' -and (Get-Date) -lt $deadline) { Start-Sleep -Seconds 2 }
        if ((Get-VmState) -ne 'poweroff') { Invoke-VBox @('controlvm', $vm, 'poweroff') | Out-Null; Start-Sleep -Seconds 3 }
    }
    Invoke-VBox @('snapshot', $vm, 'restore', $snapshot) | Out-Null
}

function Invoke-Guest([string]$Exe, [string[]]$Arguments) {
    $all = @('guestcontrol', $vm, 'run', '--username', 'Ubehage', '--exe', $Exe, '--wait-stdout', '--wait-stderr', '--', (Split-Path $Exe -Leaf))
    $all += $Arguments
    $ErrorActionPreference = 'Continue'
    $output = & $vbox @all 2>&1
    return [pscustomobject]@{ Code = $LASTEXITCODE; Output = ($output | ForEach-Object { "$_" }) }
}

function Copy-RepositoryIn {
    $stage = Join-Path ([IO.Path]::GetTempPath()) ('ube-vm-' + [guid]::NewGuid())
    New-Item -ItemType Directory -Path $stage | Out-Null
    try {
        foreach ($folder in @('bootstrap', 'compiler', 'std-lib')) {
            $source = Join-Path $repo $folder
            if (Test-Path $source) { Copy-Item -Path $source -Destination (Join-Path $stage $folder) -Recurse }
        }
        $zip = Join-Path ([IO.Path]::GetTempPath()) 'ube-vm.zip'
        if (Test-Path $zip) { Remove-Item $zip -Force }
        Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $zip
        Invoke-VBox @('guestcontrol', $vm, 'copyto', '--username', 'Ubehage', '--target-directory', 'C:\Users\Ubehage\', $zip) | Out-Null
        $unpack = "Remove-Item -Recurse -Force '$guestRoot' -ErrorAction SilentlyContinue; Expand-Archive -Path 'C:\Users\Ubehage\ube-vm.zip' -DestinationPath '$guestRoot' -Force"
        $result = Invoke-Guest $guestPs @('-NoProfile', '-Command', $unpack)
        if ($result.Code -ne 0) { throw ("Unpacking on the build machine failed: " + ($result.Output -join "`n")) }
    }
    finally {
        Remove-Item -Recurse -Force $stage -ErrorAction SilentlyContinue
    }
}

function Copy-FileOut([string]$GuestPath, [string]$LocalFolder) {
    if (-not (Test-Path $LocalFolder)) { New-Item -ItemType Directory -Path $LocalFolder | Out-Null }
    Invoke-VBox @('guestcontrol', $vm, 'copyfrom', '--username', 'Ubehage', '--target-directory', ($LocalFolder.TrimEnd('\') + '\'), $GuestPath) | Out-Null
}

function Invoke-Make([string]$GuestProject) {
    $log = [IO.Path]::ChangeExtension($GuestProject, '.make.log')
    $result = Invoke-Guest $guestPs @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "$guestRoot\compiler\tests\support\guest-make.ps1", '-Project', $GuestProject, '-Log', $log)
    $result.Output | ForEach-Object { Write-Output "  vb6: $_" }
    return ($result.Code -eq 0)
}

$failed = $false
Start-Machine
try {
    Copy-RepositoryIn
    if ($Seed) {
        Write-Output 'Making the seed with VB6 ...'
        if (Invoke-Make "$guestRoot\bootstrap\UBE-Bootstrap.vbp") {
            Copy-FileOut "$guestRoot\bootstrap\bin\UBE-Bootstrap.exe" (Join-Path $repo 'bootstrap\bin')
            Write-Output 'Seed copied to bootstrap\bin\UBE-Bootstrap.exe'
        }
        else { $failed = $true; Write-Output 'The seed was not made.' }
    }
    foreach ($name in $Record) {
        $folder = "$guestRoot\compiler\tests\programs\$name"
        Write-Output "Recording $name with VB6 ..."
        if (-not (Invoke-Make "$folder\$name.vbp")) { $failed = $true; Write-Output "  $name was not made."; continue }
        $run = Invoke-Guest "$folder\$name.exe" @()
        $text = (($run.Output | ForEach-Object { $_.TrimEnd() }) -join "`r`n") + "`r`n"
        $target = Join-Path $repo "compiler\tests\programs\$name\expected.txt"
        [IO.File]::WriteAllText($target, $text, (New-Object Text.UTF8Encoding($false)))
        Write-Output "  exit code $($run.Code); $($run.Output.Count) lines written to expected.txt"
    }
}
finally {
    if (-not $Keep) { Stop-Machine }
}
if ($failed) { exit 1 }
exit 0
